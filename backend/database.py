"""Use one short-lived MySQL connection per unit of work."""

import logging
from contextlib import contextmanager

import mysql.connector

from backend.config import database_options
from backend.exceptions import DatabaseError, translate_error

logger = logging.getLogger(__name__)


@contextmanager
def connection():
    stage = "connect"
    try:
        with mysql.connector.connect(**database_options()) as db:
            stage = "query"
            try:
                yield db
                stage = "commit"
                db.commit()
            except Exception:
                try:
                    db.rollback()
                except mysql.connector.Error as rollback_error:
                    # A lost connection can break rollback too. Keep the first failure.
                    logger.warning("Rollback failed (code=%s)", rollback_error.errno)
                raise
            stage = "close"
    except mysql.connector.Error as error:
        raise translate_error(error, stage) from error


def check_connection():
    with connection() as db, db.cursor() as cursor:
        cursor.execute("SELECT DATABASE(), CURRENT_USER(), @@session.time_zone")
        database, account, zone = cursor.fetchone()
        cursor.execute("SELECT movie_id, community_score FROM movie_scores LIMIT 0")
        cursor.fetchall()
        print(f"Connected to {database} as {account} (UTC{zone}). Catalog accessible.")


if __name__ == "__main__":
    try:
        check_connection()
    except (DatabaseError, ValueError) as error:
        raise SystemExit(str(error)) from None
