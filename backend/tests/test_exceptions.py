"""Exercise failures that are difficult to produce reliably on a live server."""

import unittest
from io import StringIO
from unittest.mock import patch

from mysql.connector import Error

from backend.database import connection
from backend.exceptions import DatabaseError, DatabaseUnavailable
from MovieReview import main


@patch("backend.database.database_options", return_value={})
@patch("backend.database.mysql.connector.connect")
class FailureTests(unittest.TestCase):
    def test_cli_recovers_without_printing_driver_details(self, connect, options):
        connect.side_effect = Error(errno=1045, msg="private login details")
        with patch("builtins.input", side_effect=["1", "5"]), self.assertLogs("backend"):
            with patch("sys.stdout", new_callable=StringIO) as output:
                main()
        self.assertIn("account and permissions", output.getvalue())
        self.assertNotIn("private login details", output.getvalue())

    def test_offline_server_never_enters_transaction(self, connect, options):
        connect.side_effect = Error(errno=2003, msg="private hostname")
        with self.assertLogs("backend.exceptions") as logs:
            with self.assertRaises(DatabaseUnavailable) as failure:
                with connection():
                    self.fail("A failed connection must never run the query")
        self.assertIs(failure.exception.__cause__, connect.side_effect)
        self.assertIn("2003", logs.output[0])
        self.assertNotIn("private hostname", str(failure.exception))

    def test_bad_sql_is_logged_without_the_query(self, connect, options):
        with self.assertLogs("backend.exceptions") as logs:
            with self.assertRaises(DatabaseError) as failure:
                with connection() as db:
                    raise Error(errno=1064, msg="private SQL")
        db.rollback.assert_called_once()
        db.commit.assert_not_called()
        self.assertIn("1064", logs.output[0])
        self.assertNotIn("private SQL", str(logs.output) + str(failure.exception))

    def test_failed_rollback_preserves_commit_error(self, connect, options):
        original = Error(errno=2013, msg="connection lost")
        with self.assertLogs("backend", level="WARNING"):
            with self.assertRaisesRegex(DatabaseError, "confirm the save") as failure:
                with connection() as db:
                    db.commit.side_effect = original
                    db.rollback.side_effect = Error(errno=2006, msg="offline")
        self.assertIs(failure.exception.__cause__, original)
        db.rollback.assert_called_once()
        connect.return_value.__exit__.assert_called_once()
