-- MySQL 8.0.16+ (enforced CHECK constraints). Run on a fresh schema.
-- For the original CLI database, run archive_legacy.sql once first.
-- Store all DATETIME values in UTC. watched_on is the viewer's local date.
CREATE DATABASE IF NOT EXISTS movie_db CHARACTER SET utf8mb4;
USE movie_db;
SET default_storage_engine = InnoDB;


CREATE TABLE IF NOT EXISTS users (
    user_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    email VARCHAR(254) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE IF NOT EXISTS user_profiles (
    user_id BIGINT UNSIGNED PRIMARY KEY,
    display_name VARCHAR(100),
    bio TEXT,
    avatar_url VARCHAR(2048),
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS user_settings (
    user_id BIGINT UNSIGNED PRIMARY KEY,
    is_private BOOLEAN NOT NULL DEFAULT FALSE,
    review_visibility ENUM('public','followers','private') NOT NULL DEFAULT 'public',
    watchlist_visibility ENUM('public','followers','private') NOT NULL DEFAULT 'private',
    favorites_visibility ENUM('public','followers','private') NOT NULL DEFAULT 'public',
    message_policy ENUM('anyone','requests','mutuals','nobody') NOT NULL DEFAULT 'requests',
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS follows (
    follower_id BIGINT UNSIGNED NOT NULL,
    following_id BIGINT UNSIGNED NOT NULL,
    status ENUM('pending','accepted') NOT NULL DEFAULT 'pending',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (follower_id, following_id),
    INDEX (following_id, status),
    CHECK (follower_id <> following_id),
    FOREIGN KEY (follower_id) REFERENCES users(user_id),
    FOREIGN KEY (following_id) REFERENCES users(user_id)
);

CREATE TABLE IF NOT EXISTS blocked_users (
    blocker_id BIGINT UNSIGNED NOT NULL,
    blocked_id BIGINT UNSIGNED NOT NULL,
    PRIMARY KEY (blocker_id, blocked_id),
    CHECK (blocker_id <> blocked_id),
    FOREIGN KEY (blocker_id) REFERENCES users(user_id),
    FOREIGN KEY (blocked_id) REFERENCES users(user_id)
);

-- Catalog. Manually approved films may have no provider ID.
CREATE TABLE IF NOT EXISTS movies (
    movie_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    tmdb_id BIGINT UNSIGNED UNIQUE,
    imdb_id VARCHAR(20) UNIQUE,
    title VARCHAR(255) NOT NULL,
    director VARCHAR(255),
    release_year SMALLINT UNSIGNED,
    release_date DATE,
    overview TEXT,
    runtime_minutes SMALLINT UNSIGNED,
    poster_url VARCHAR(2048),
    original_language VARCHAR(16),
    credits JSON,
    INDEX (title, release_year),
    INDEX (release_date),
    CHECK (CHAR_LENGTH(TRIM(title)) > 0),
    CHECK (release_year = YEAR(release_date))
);

CREATE TABLE IF NOT EXISTS genres (
    genre_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(80) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS movie_genres (
    movie_id BIGINT UNSIGNED NOT NULL,
    genre_id INT UNSIGNED NOT NULL,
    PRIMARY KEY (movie_id, genre_id),
    FOREIGN KEY (movie_id) REFERENCES movies(movie_id) ON DELETE CASCADE,
    FOREIGN KEY (genre_id) REFERENCES genres(genre_id)
);

CREATE TABLE IF NOT EXISTS movie_ratings (
    movie_id BIGINT UNSIGNED NOT NULL,
    source ENUM('imdb','rt_critics','rt_audience') NOT NULL,
    score DECIMAL(4,1) NOT NULL,
    fetched_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (movie_id, source),
    CHECK (score BETWEEN 0 AND IF(source = 'imdb', 10, 100)),
    FOREIGN KEY (movie_id) REFERENCES movies(movie_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS movie_requests (
    request_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    title VARCHAR(255) NOT NULL CHECK (CHAR_LENGTH(TRIM(title)) > 0),
    release_year SMALLINT UNSIGNED,
    director VARCHAR(255),
    description TEXT,
    reference_url VARCHAR(2048),
    notes TEXT,
    status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
    movie_id BIGINT UNSIGNED,
    submitted_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK ((status = 'approved') = (movie_id IS NOT NULL)),
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (movie_id) REFERENCES movies(movie_id)
);

-- One row per viewing, even for multiple viewings on the same day.
CREATE TABLE IF NOT EXISTS watch_history (
    watch_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    movie_id BIGINT UNSIGNED NOT NULL,
    watched_on DATE NOT NULL,
    logged_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX (user_id, movie_id, watched_on),
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (movie_id) REFERENCES movies(movie_id)
);

CREATE TABLE IF NOT EXISTS reviews (
    review_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    watch_id BIGINT UNSIGNED NOT NULL UNIQUE,
    rating DECIMAL(5,3) NOT NULL,
    body TEXT,
    created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
    INDEX (created_at),
    CHECK (rating BETWEEN 0 AND 10 AND MOD(rating, 0.5) = 0),
    FOREIGN KEY (watch_id) REFERENCES watch_history(watch_id) ON DELETE CASCADE
);

-- Render the lowest occupied position first, then expand in display_order.
CREATE TABLE IF NOT EXISTS review_recommendations (
    review_id BIGINT UNSIGNED NOT NULL,
    movie_id BIGINT UNSIGNED NOT NULL,
    display_order TINYINT UNSIGNED NOT NULL CHECK (display_order BETWEEN 1 AND 3),
    PRIMARY KEY (review_id, display_order),
    UNIQUE (review_id, movie_id),
    FOREIGN KEY (review_id) REFERENCES reviews(review_id) ON DELETE CASCADE,
    FOREIGN KEY (movie_id) REFERENCES movies(movie_id)
);

CREATE TABLE IF NOT EXISTS review_likes (
    review_id BIGINT UNSIGNED NOT NULL,
    user_id BIGINT UNSIGNED NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (review_id, user_id),
    FOREIGN KEY (review_id) REFERENCES reviews(review_id) ON DELETE CASCADE,
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS review_comments (
    comment_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    review_id BIGINT UNSIGNED NOT NULL,
    user_id BIGINT UNSIGNED NOT NULL,
    parent_id BIGINT UNSIGNED,
    body TEXT NOT NULL CHECK (CHAR_LENGTH(TRIM(body)) > 0),
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (review_id, comment_id),
    FOREIGN KEY (review_id) REFERENCES reviews(review_id) ON DELETE CASCADE,
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (review_id, parent_id) REFERENCES review_comments(review_id, comment_id) ON DELETE CASCADE
);

-- Personal lists
CREATE TABLE IF NOT EXISTS watchlist (
    user_id BIGINT UNSIGNED NOT NULL,
    movie_id BIGINT UNSIGNED NOT NULL,
    added_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, movie_id),
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (movie_id) REFERENCES movies(movie_id)
);

CREATE TABLE IF NOT EXISTS favorites (
    user_id BIGINT UNSIGNED NOT NULL,
    movie_id BIGINT UNSIGNED NOT NULL,
    added_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, movie_id),
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (movie_id) REFERENCES movies(movie_id)
);

CREATE TABLE IF NOT EXISTS collections (
    collection_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    name VARCHAR(150) NOT NULL,
    description TEXT,
    visibility ENUM('public','followers','private') NOT NULL DEFAULT 'private',
    UNIQUE (user_id, name),
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS collection_movies (
    collection_id BIGINT UNSIGNED NOT NULL,
    movie_id BIGINT UNSIGNED NOT NULL,
    added_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (collection_id, movie_id),
    FOREIGN KEY (collection_id) REFERENCES collections(collection_id) ON DELETE CASCADE,
    FOREIGN KEY (movie_id) REFERENCES movies(movie_id)
);

-- Messaging. Retain membership rows for historical messages.
CREATE TABLE IF NOT EXISTS conversations (
    conversation_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS conversation_members (
    conversation_id BIGINT UNSIGNED NOT NULL,
    user_id BIGINT UNSIGNED NOT NULL,
    status ENUM('pending','active','left') NOT NULL DEFAULT 'pending',
    PRIMARY KEY (conversation_id, user_id),
    FOREIGN KEY (conversation_id) REFERENCES conversations(conversation_id) ON DELETE CASCADE,
    FOREIGN KEY (user_id) REFERENCES users(user_id)
);

CREATE TABLE IF NOT EXISTS messages (
    message_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    conversation_id BIGINT UNSIGNED NOT NULL,
    sender_id BIGINT UNSIGNED NOT NULL,
    body TEXT,
    sent_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    INDEX (conversation_id, sent_at),
    FOREIGN KEY (conversation_id, sender_id)
        REFERENCES conversation_members(conversation_id, user_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS message_attachments (
    attachment_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    message_id BIGINT UNSIGNED NOT NULL,
    storage_key VARCHAR(512) NOT NULL,
    mime_type VARCHAR(80) NOT NULL CHECK (mime_type LIKE 'image/%'),
    FOREIGN KEY (message_id) REFERENCES messages(message_id) ON DELETE CASCADE
);

-- Discussions and activity
CREATE TABLE IF NOT EXISTS discussion_threads (
    thread_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    movie_id BIGINT UNSIGNED,
    title VARCHAR(255) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX (created_at),
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (movie_id) REFERENCES movies(movie_id)
);

CREATE TABLE IF NOT EXISTS discussion_posts (
    post_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    thread_id BIGINT UNSIGNED NOT NULL,
    user_id BIGINT UNSIGNED NOT NULL,
    parent_id BIGINT UNSIGNED,
    body TEXT NOT NULL CHECK (CHAR_LENGTH(TRIM(body)) > 0),
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (thread_id, post_id),
    FOREIGN KEY (thread_id) REFERENCES discussion_threads(thread_id) ON DELETE CASCADE,
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (thread_id, parent_id) REFERENCES discussion_posts(thread_id, post_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS post_likes (
    post_id BIGINT UNSIGNED NOT NULL,
    user_id BIGINT UNSIGNED NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (post_id, user_id),
    FOREIGN KEY (post_id) REFERENCES discussion_posts(post_id) ON DELETE CASCADE,
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS notifications (
    notification_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    recipient_id BIGINT UNSIGNED NOT NULL,
    actor_id BIGINT UNSIGNED NOT NULL,
    event_type VARCHAR(50) NOT NULL,
    review_id BIGINT UNSIGNED,
    post_id BIGINT UNSIGNED,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    read_at DATETIME,
    INDEX (recipient_id, read_at, created_at),
    FOREIGN KEY (recipient_id) REFERENCES users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (actor_id) REFERENCES users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (review_id) REFERENCES reviews(review_id) ON DELETE CASCADE,
    FOREIGN KEY (post_id) REFERENCES discussion_posts(post_id) ON DELETE CASCADE
);

-- Reporting. These views serve the backend, not direct access by end users.
CREATE OR REPLACE VIEW user_watch_totals AS
SELECT u.user_id, COUNT(w.watch_id) AS total_viewings,
       COUNT(DISTINCT w.movie_id) AS unique_movies
FROM users u LEFT JOIN watch_history w ON w.user_id = u.user_id
GROUP BY u.user_id;

CREATE OR REPLACE VIEW movie_watch_counts AS
SELECT user_id, movie_id, COUNT(*) AS times_watched, MAX(watched_on) AS last_watched
FROM watch_history GROUP BY user_id, movie_id;

-- Prefer the latest reviewed viewing, breaking same-day ties by submission.
CREATE OR REPLACE VIEW latest_movie_ratings AS
SELECT user_id, movie_id, review_id, rating
FROM (
    SELECT w.user_id, w.movie_id, r.review_id, r.rating,
           ROW_NUMBER() OVER (
               PARTITION BY w.user_id, w.movie_id
               ORDER BY w.watched_on DESC, r.created_at DESC, r.review_id DESC
           ) AS position_number
    FROM watch_history w JOIN reviews r ON r.watch_id = w.watch_id
) ranked
WHERE position_number = 1;

CREATE OR REPLACE VIEW movie_scores AS
SELECT m.movie_id, m.title, COALESCE(c.raters, 0) AS raters, c.community_score,
       e.imdb_score, e.rt_critics_percent, e.rt_audience_percent
FROM movies m
LEFT JOIN (
    SELECT movie_id, COUNT(*) AS raters, ROUND(AVG(rating), 2) AS community_score
    FROM latest_movie_ratings GROUP BY movie_id
) c ON c.movie_id = m.movie_id
LEFT JOIN (
    SELECT movie_id,
           MAX(CASE WHEN source = 'imdb' THEN score END) AS imdb_score,
           MAX(CASE WHEN source = 'rt_critics' THEN score END) AS rt_critics_percent,
           MAX(CASE WHEN source = 'rt_audience' THEN score END) AS rt_audience_percent
    FROM movie_ratings GROUP BY movie_id
) e ON e.movie_id = m.movie_id;

