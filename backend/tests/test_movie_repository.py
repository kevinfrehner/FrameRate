"""Integration tests using a separate MySQL server and real schema constraints."""

import os
import unittest
from unittest.mock import patch

from backend.database import connection
from backend.exceptions import DuplicateRecord, InvalidRecord, NotFound, RelationshipError
from backend.repositories import movies
from backend.tests.mysql_server import disposable_mysql


@unittest.skipUnless(os.getenv("RUN_MYSQL_TESTS") == "1", "opt in with RUN_MYSQL_TESTS=1")
class MovieRepositoryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        options = cls.enterClassContext(disposable_mysql())
        cls.enterClassContext(patch("backend.database.database_options", return_value=options))

    def test_committed_movie_is_visible_then_deleted(self):
        with connection() as db:
            movie_id = movies.add_movie(db, "Director's Cut", "Test Director", 2020)
        self.assertFalse(db.is_connected())
        with connection() as db:
            titles = {row["movie_id"]: row["title"] for row in movies.list_movies(db)}
            self.assertEqual(titles[movie_id], "Director's Cut")
            movies.delete_movie(db, movie_id)
        with self.assertRaisesRegex(NotFound, "Movie"):
            with connection() as db:
                movies.delete_movie(db, movie_id)

    def test_failed_second_insert_undoes_first_insert(self):
        with self.assertRaises(InvalidRecord):
            with connection() as db:
                movie_id = movies.add_movie(db, "Should disappear", "Test Director", 2021)
                movies.add_movie(db, "   ", "Invalid title", 2021)
        self.assertFalse(db.is_connected())
        with connection() as db:
            self.assertNotIn(movie_id, [row["movie_id"] for row in movies.list_movies(db)])

    def test_duplicate_account_messages(self):
        insert = "INSERT INTO users (username,email,password_hash) VALUES (%s,%s,'disabled')"
        for username, email, field in [
            ("alex", "other@example.invalid", "username"),
            ("other", "alex@example.invalid", "email"),
        ]:
            with self.subTest(field=field), self.assertRaisesRegex(DuplicateRecord, field):
                with connection() as db, db.cursor() as cursor:
                    cursor.execute(insert, ("alex", "alex@example.invalid"))
                    cursor.execute(insert, (username, email))

    def test_orphaned_review_is_rejected(self):
        with self.assertRaises(RelationshipError):
            with connection() as db, db.cursor() as cursor:
                cursor.execute("INSERT INTO reviews (watch_id,rating) VALUES (0,8)")

    def test_rating_changes_and_referenced_movie(self):
        with connection() as db, db.cursor() as cursor:
            movie_id = movies.add_movie(db, "Reviewed film", "Director", 2022)
            cursor.execute("INSERT INTO users (username,email,password_hash) "
                           "VALUES ('sam','sam@example.invalid','disabled')")
            cursor.execute("INSERT INTO watch_history (user_id,movie_id,watched_on) "
                           "VALUES (%s,%s,CURRENT_DATE)", (cursor.lastrowid, movie_id))
            cursor.execute("INSERT INTO reviews (watch_id,rating) VALUES (%s,0)", (cursor.lastrowid,))
            review_id = cursor.lastrowid
            self.assertEqual(movies.update_rating(db, review_id, "8.5"), 1)
            self.assertEqual(movies.update_rating(db, review_id, "8.5"), 0)
        # Bypass Python validation to exercise the database's own CHECK.
        with self.assertRaises(InvalidRecord):
            with connection() as db, db.cursor() as cursor:
                cursor.execute("UPDATE reviews SET rating=8.25 WHERE review_id=%s", (review_id,))
        with self.assertRaises(RelationshipError):
            with connection() as db:
                movies.delete_movie(db, movie_id)
        with self.assertRaisesRegex(NotFound, "Review"):
            with connection() as db:
                movies.update_rating(db, 0, "9")
        with connection() as db:
            scores = {row["movie_id"]: row["community_score"] for row in movies.list_movies(db)}
            self.assertEqual(scores[movie_id], 8.5)
