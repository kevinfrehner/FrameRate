-- Optional one-time preparation ONLY for the old single-table MovieReview.py database.
-- Run before schema.sql. This keeps the old data separate and does not import it.
-- Do not run on the new schema. RENAME commits immediately.
USE movie_db;
RENAME TABLE movies TO movies_cli_archive;
