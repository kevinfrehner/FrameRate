-- Workbench examples. Substitute IDs for development data.
USE movie_db;
SET @viewer = 1, @movie = 1, @review = 1;

SELECT * FROM user_watch_totals WHERE user_id = @viewer;
SELECT * FROM movie_watch_counts WHERE user_id = @viewer ORDER BY last_watched DESC;
SELECT * FROM movie_scores WHERE movie_id = @movie;

-- After checking access to the review, show row one and expand for the rest.
SELECT m.movie_id, m.title, m.poster_url, rr.display_order
FROM review_recommendations rr JOIN movies m ON m.movie_id = rr.movie_id
WHERE rr.review_id = @review ORDER BY rr.display_order;

-- Set to 1 for Following, 0 for public trending reviews from the past week.
SET @following_only = 0;
SELECT r.review_id, u.username, m.movie_id, m.title, r.rating, r.body, r.created_at,
       (SELECT COUNT(*) FROM review_likes l WHERE l.review_id = r.review_id) AS likes,
       (SELECT COUNT(*) FROM review_comments c WHERE c.review_id = r.review_id) AS comments
FROM reviews r
JOIN watch_history w ON w.watch_id = r.watch_id
JOIN movies m ON m.movie_id = w.movie_id
JOIN users u ON u.user_id = w.user_id
JOIN user_settings s ON s.user_id = u.user_id
LEFT JOIN follows f ON f.follower_id = @viewer AND f.following_id = u.user_id AND f.status = 'accepted'
WHERE r.created_at >= UTC_TIMESTAMP() - INTERVAL 7 DAY
  AND ((@following_only = 1 AND f.follower_id IS NOT NULL AND s.review_visibility IN ('public','followers'))
    OR (@following_only = 0 AND s.is_private = FALSE AND s.review_visibility = 'public'))
  AND NOT EXISTS (
      SELECT 1 FROM blocked_users b
      WHERE (b.blocker_id = @viewer AND b.blocked_id = u.user_id)
         OR (b.blocker_id = u.user_id AND b.blocked_id = @viewer)
  )
ORDER BY likes DESC, comments DESC, r.created_at DESC LIMIT 30;

SELECT movie_id, title, poster_url, release_date FROM movies
WHERE release_date BETWEEN UTC_DATE() - INTERVAL 30 DAY AND UTC_DATE()
ORDER BY release_date DESC LIMIT 30;
