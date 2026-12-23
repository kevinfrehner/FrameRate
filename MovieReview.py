"""Local catalog CLI. Run from the project root with the backend virtual environment."""

from backend.database import connection
from backend.exceptions import ApplicationError
from backend.repositories import movies


def main():
    while True:
        print("\nMovie Database\n1. View movies\n2. Add movie\n3. Update review rating"
              "\n4. Delete movie\n5. Exit")
        choice = input("Choose an option: ").strip()
        if choice == "5":
            break
        if choice not in {"1", "2", "3", "4"}:
            print("Invalid choice.")
            continue

        try:
            if choice == "1":
                with connection() as db:
                    rows = movies.list_movies(db)
                for row in rows:
                    print(row)
            elif choice == "2":
                title = input("Title: ").strip()
                director = input("Director: ").strip()
                year = int(input("Release year: "))
                with connection() as db:
                    movie_id = movies.add_movie(db, title, director, year)
                print(f"Movie added with ID {movie_id}.")
            elif choice == "3":
                review_id = int(input("Review ID: "))
                rating = input("New rating: ").strip()
                with connection() as db:
                    changed = movies.update_rating(db, review_id, rating)
                print("Rating updated." if changed else "Rating unchanged.")
            else:
                movie_id = int(input("Movie ID: "))
                with connection() as db:
                    movies.delete_movie(db, movie_id)
                print("Movie deleted.")
        except ValueError as exc:
            print(f"Invalid input or configuration: {exc}")
        except ApplicationError as exc:
            print(exc)


if __name__ == "__main__":
    main()
