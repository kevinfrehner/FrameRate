"""Catalog queries for the local CLI. The caller owns the transaction."""

from decimal import Decimal, InvalidOperation

from backend.exceptions import NotFound


def list_movies(db):
    with db.cursor(dictionary=True) as cursor:
        cursor.execute("""
            SELECT m.movie_id, m.title, m.director, m.release_year, s.community_score
            FROM movies m JOIN movie_scores s ON s.movie_id = m.movie_id
            ORDER BY m.title, m.movie_id
        """)
        return cursor.fetchall()


def add_movie(db, title, director, year):
    with db.cursor() as cursor:
        cursor.execute(
            "INSERT INTO movies (title, director, release_year) VALUES (%s, %s, %s)",
            (title, director, year),
        )
        return cursor.lastrowid


def update_rating(db, review_id, rating):
    try:
        value = Decimal(str(rating))
    except InvalidOperation:
        raise ValueError("Enter a numeric rating.") from None
    if not value.is_finite() or not 0 <= value <= 10 or value % Decimal("0.5"):
        raise ValueError("Use half-point increments from 0 to 10.")
    with db.cursor() as cursor:
        cursor.execute(
            "UPDATE reviews SET rating = %s WHERE review_id = %s",
            (value, review_id),
        )
        if cursor.rowcount:
            return cursor.rowcount
        # MySQL also reports zero changed rows for an unchanged rating.
        cursor.execute("SELECT 1 FROM reviews WHERE review_id = %s", (review_id,))
        if cursor.fetchone() is None:
            raise NotFound("Review not found.")
        return 0


def delete_movie(db, movie_id):
    with db.cursor() as cursor:
        cursor.execute("DELETE FROM movies WHERE movie_id = %s", (movie_id,))
        if not cursor.rowcount:
            raise NotFound("Movie not found.")
        return cursor.rowcount
