-- Run on a development database after schema.sql, in a new session.
-- Test data rolls back. Auto-increment IDs can still advance.
USE movie_db;
START TRANSACTION;
SET @tag = UUID();
INSERT INTO users (username, email, password_hash)
VALUES (@tag, CONCAT(@tag,'@example.invalid'), 'disabled');
SET @a = LAST_INSERT_ID();
INSERT INTO users (username, email, password_hash)
VALUES (CONCAT('b',@tag), CONCAT('b',@tag,'@example.invalid'), 'disabled');
SET @b = LAST_INSERT_ID();

INSERT INTO movies (title) VALUES ('Test film');
SET @film = LAST_INSERT_ID();
INSERT INTO movies (title) VALUES ('Similar A');
SET @one = LAST_INSERT_ID();
INSERT INTO movies (title) VALUES ('Similar B');
SET @two = LAST_INSERT_ID();
INSERT INTO movies (title) VALUES ('Similar C');
SET @three = LAST_INSERT_ID();

INSERT INTO watch_history (user_id,movie_id,watched_on) VALUES (@a,@film,'2025-01-01');
INSERT INTO reviews (watch_id,rating) VALUES (LAST_INSERT_ID(),0);
INSERT INTO watch_history (user_id,movie_id,watched_on) VALUES (@a,@film,'2025-02-01');
INSERT INTO reviews (watch_id,rating) VALUES (LAST_INSERT_ID(),10);
SET @review = LAST_INSERT_ID();
INSERT INTO watch_history (user_id,movie_id,watched_on) VALUES (@b,@film,'2025-01-01');
INSERT INTO reviews (watch_id,rating,body) VALUES (LAST_INSERT_ID(),7.5,'Test review');
INSERT INTO watch_history (user_id,movie_id,watched_on) VALUES (@a,@film,'2025-03-01');
SET @unrated = LAST_INSERT_ID();
INSERT INTO review_recommendations VALUES (@review,@one,1),(@review,@two,2),(@review,@three,3);
INSERT INTO movie_ratings (movie_id,source,score) VALUES (@film,'imdb',8.1),(@film,'rt_critics',92);

-- IGNORE converts expected constraint failures to warnings. No row should be added.
INSERT IGNORE INTO reviews (watch_id,rating) VALUES (@unrated,6.25),(@unrated,-0.5),(@unrated,10.5);
INSERT IGNORE INTO review_recommendations VALUES (@review,@film,4);

SELECT
    EXISTS (SELECT 1 FROM user_watch_totals WHERE user_id=@a AND total_viewings=3 AND unique_movies=1) AS counts_ok,
    EXISTS (SELECT 1 FROM movie_scores WHERE movie_id=@film AND raters=2 AND community_score=8.75
            AND imdb_score=8.1 AND rt_critics_percent=92) AS scores_ok,
    NOT EXISTS (SELECT 1 FROM reviews WHERE watch_id=@unrated) AS rating_limits_ok,
    (SELECT COUNT(*) FROM review_recommendations WHERE review_id=@review)=3 AS recommendations_ok;
ROLLBACK;
SELECT NOT EXISTS (SELECT 1 FROM users WHERE username=@tag) AS rollback_ok;
