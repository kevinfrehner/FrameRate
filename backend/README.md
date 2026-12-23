# Python backend

Run from the project root in PowerShell. The local environment uses Python 3.13.
For a fresh checkout, initialize MySQL with `database/schema.sql` and run
the following commands once. Keep an existing backend/.env intact.

```powershell
python -m venv backend\.venv
backend\.venv\Scripts\python.exe -m pip install -r backend\requirements.txt
if (!(Test-Path backend\.env)) { Copy-Item backend\.env.example backend\.env }
```

Fill in backend/.env with a dedicated MySQL account. Process environment
variables override this file. The catalog CLI uses SELECT, INSERT and DELETE
on movies, SELECT on movie_scores, and SELECT plus UPDATE(rating) on reviews.
Use a separate administrator account to apply schema changes.

## Verification

```powershell
backend\.venv\Scripts\python.exe -m unittest discover -s backend/tests -v
backend\.venv\Scripts\python.exe -m backend.database
backend\.venv\Scripts\python.exe MovieReview.py
```

The first command runs offline by default. The second checks the connection and view.
The third opens the local administrative CLI. It adds titles without ratings
and edits existing reviews by review ID. Only use it with trusted operators.

Repositories receive a connection from the caller. Group related queries in
one `with connection() as db:` block. Normal exit commits, exceptions roll
back, and the connection closes on exit. Keep prompts outside the block.

## BACK-06 — Handling failures

Catch `ApplicationError` outside the connection block, as in `MovieReview.py`.
If you catch a failed write inside the block and return normally, the earlier
writes could still commit. Let the exception reach the connection manager.
It attempts rollback, closes the session, then translates driver errors into
application errors. Python keeps the original error in `__cause__` for debugging.
Display the translated message only. Logs use the stage, error number and SQLSTATE
for unexpected failures. If a commit loses its response, check whether the row
exists before retrying.

## BACK-07 — Running the MySQL integration tests

Use Python 3.13 and a locally installed MySQL server executable. Adjust the
path if your installation differs. Workbench alone does not supply mysqld.

```powershell
$env:MYSQLD_PATH = 'C:\Program Files\MySQL\MySQL Server 9.7\bin\mysqld.exe'
$env:RUN_MYSQL_TESTS = '1'
try {
    backend\.venv\Scripts\python.exe -m unittest discover -s backend/tests -v
} finally {
    Remove-Item Env:RUN_MYSQL_TESTS
}
```

The five integration tests share a temporary local server. Each run creates a
fresh data directory, port, password and `movie_db_test` schema. The fixture
checks the server's data directory before applying the schema, overrides the
connection settings for the test class, then shuts down the server and removes
its files. You don't need to create a database or grant privileges manually.
Without the opt-in variable, these tests appear as skipped.

### Trace a rollback in VS Code

1. Open `backend/tests/test_movie_repository.py` and find
   `test_failed_second_insert_undoes_first_insert`.
2. Set breakpoints on the blank-title insert, `db.rollback()` in
   `backend/database.py`, and the final `assertNotIn` in the test.
3. In a VS Code Python Debug Terminal, set both environment variables above
   and run the following command.

```powershell
backend\.venv\Scripts\python.exe -m unittest backend.tests.test_movie_repository.MovieRepositoryTests.test_failed_second_insert_undoes_first_insert -v
```

The first insert receives an ID. The second violates the title constraint.
The final assertion checks that a new connection cannot see the first row.
MySQL can still consume the auto-increment ID when it rolls back an insert.
