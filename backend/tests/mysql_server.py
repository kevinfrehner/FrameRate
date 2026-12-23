"""Start a disposable MySQL instance without reading the application .env."""

import os
from pathlib import Path
import secrets
import shutil
import socket
import subprocess
import tempfile
import time
from contextlib import contextmanager

import mysql.connector

SCHEMA = Path(__file__).resolve().parents[2] / "database" / "schema.sql"


@contextmanager
def disposable_mysql():
    executable = os.getenv("MYSQLD_PATH") or shutil.which("mysqld")
    if not executable:
        raise RuntimeError("Set MYSQLD_PATH to the full path of the MySQL server executable.")

    with tempfile.TemporaryDirectory(prefix="movie-test-") as folder:
        root = Path(folder)
        data = root / "data"
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]

        args = [executable, "--no-defaults", f"--datadir={data}"]
        flags = getattr(subprocess, "CREATE_NO_WINDOW", 0)
        subprocess.run([*args, "--initialize"], check=True, creationflags=flags, timeout=90)
        password = secrets.token_urlsafe(32)
        init = root / "setup.sql"
        init.write_text(
            f"CREATE USER 'runner'@'localhost' IDENTIFIED BY '{password}';\n"
            "GRANT ALL ON movie_db_test.* TO 'runner'@'localhost';\n"
            "GRANT SHUTDOWN ON *.* TO 'runner'@'localhost';\n",
            encoding="utf-8",
        )
        server = subprocess.Popen([
            *args, "--mysqlx=OFF", "--bind-address=127.0.0.1",
            f"--port={port}", f"--init-file={init}",
        ], creationflags=flags)
        options = dict(host="127.0.0.1", port=port, user="runner", password=password,
                       connection_timeout=2, time_zone="+00:00", autocommit=False)
        try:
            deadline = time.monotonic() + 45
            while True:
                try:
                    admin = mysql.connector.connect(**options)
                    break
                except mysql.connector.Error:
                    if server.poll() is not None or time.monotonic() > deadline:
                        raise
                    time.sleep(0.25)

            with admin, admin.cursor() as cursor:
                cursor.execute("SELECT @@datadir")
                if not data.samefile(cursor.fetchone()[0]):
                    raise RuntimeError("Refusing to run against an unrelated MySQL instance.")
                try:
                    sql = SCHEMA.read_text(encoding="utf-8-sig").replace("movie_db", "movie_db_test")
                    cursor.execute(sql)
                    while cursor.nextset():
                        pass
                    yield dict(options, database="movie_db_test")
                finally:
                    cursor.execute("SHUTDOWN")
            server.wait(timeout=30)
        finally:
            if server.poll() is None:
                server.kill()
                server.wait()
