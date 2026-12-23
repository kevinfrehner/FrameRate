import os
import unittest
from unittest.mock import patch

from backend.config import database_options
from backend.database import connection
from backend.repositories.movies import update_rating


@patch.dict(os.environ, {}, clear=True)
class DatabaseTests(unittest.TestCase):
    def setUp(self):
        settings = patch("backend.config.dotenv_values", return_value={
            "DB_HOST": "localhost", "DB_NAME": "test_db",
            "DB_USER": "tester", "DB_PASSWORD": "test-only",
        })
        settings.start()
        self.addCleanup(settings.stop)

    def test_process_overrides_file(self):
        os.environ["DB_PORT"] = "3307"
        os.environ["DB_NAME"] = "override"
        options = database_options()
        self.assertEqual(options["port"], 3307)
        self.assertEqual(options["database"], "override")

    def test_invalid_settings(self):
        for port in ("0", "65536", "abc"):
            os.environ["DB_PORT"] = port
            with self.assertRaisesRegex(ValueError, "DB_PORT"):
                database_options()
        os.environ["DB_PASSWORD"] = ""
        with self.assertRaisesRegex(ValueError, "DB_PASSWORD"):
            database_options()

    @patch("backend.database.mysql.connector.connect")
    def test_commit_and_close(self, connect):
        with connection() as db:
            db.commit.assert_not_called()
        db.commit.assert_called_once()
        db.rollback.assert_not_called()
        connect.return_value.__exit__.assert_called_once()

    @patch("backend.database.mysql.connector.connect")
    def test_rollback_and_close(self, connect):
        with self.assertRaises(RuntimeError):
            with connection() as db:
                raise RuntimeError("interrupted")
        db.commit.assert_not_called()
        db.rollback.assert_called_once()
        connect.return_value.__exit__.assert_called_once()

    def test_reject_invalid_rating_before_sql(self):
        for rating in ("", "NaN", "10.5", "-1", "2.25", "4.5001"):
            with self.subTest(rating=rating), self.assertRaises(ValueError):
                update_rating(None, 1, rating)
