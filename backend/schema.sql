-- نوا — MySQL schema (یوازې د بشپړ نوي نصب لپاره)
-- که وېبپاڼه له مخکې فعاله وي، دا فایل مه اجرا کوئ؛ یوازې اړین migrations پر مخ یوسئ.
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS users (
  id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  handle VARCHAR(20) NOT NULL UNIQUE,
  name VARCHAR(40) NOT NULL,
  bio VARCHAR(160) NOT NULL DEFAULT '',
  pass_hash VARCHAR(255) NOT NULL,
  verified TINYINT(1) NOT NULL DEFAULT 0,
  created BIGINT NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS posts (
  id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id INT UNSIGNED NOT NULL,
  text TEXT NOT NULL,
  img VARCHAR(80) NULL,
  video_duration INT UNSIGNED NULL,
  created BIGINT NOT NULL,
  KEY idx_created (created),
  KEY idx_user (user_id),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS likes (
  user_id INT UNSIGNED NOT NULL, post_id INT UNSIGNED NOT NULL,
  PRIMARY KEY (user_id, post_id), KEY idx_post (post_id),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS reposts (
  user_id INT UNSIGNED NOT NULL, post_id INT UNSIGNED NOT NULL,
  PRIMARY KEY (user_id, post_id), KEY idx_post (post_id),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS bookmarks (
  user_id INT UNSIGNED NOT NULL, post_id INT UNSIGNED NOT NULL,
  PRIMARY KEY (user_id, post_id), KEY idx_post (post_id),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS comments (
  id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  post_id INT UNSIGNED NOT NULL,
  user_id INT UNSIGNED NOT NULL,
  text TEXT NOT NULL,
  created BIGINT NOT NULL,
  KEY idx_post (post_id),
  FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS follows (
  follower_id INT UNSIGNED NOT NULL, followee_id INT UNSIGNED NOT NULL,
  PRIMARY KEY (follower_id, followee_id), KEY idx_followee (followee_id),
  FOREIGN KEY (follower_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (followee_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS notifications (
  id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  to_id INT UNSIGNED NOT NULL,
  type ENUM('like','follow','reply','welcome') NOT NULL,
  from_id INT UNSIGNED NULL,
  post_id INT UNSIGNED NULL,
  created BIGINT NOT NULL,
  KEY idx_to (to_id, created),
  FOREIGN KEY (to_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS messages (
  id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  from_id INT UNSIGNED NOT NULL,
  to_id INT UNSIGNED NOT NULL,
  text TEXT NOT NULL,
  created BIGINT NOT NULL,
  KEY idx_from (from_id), KEY idx_to (to_id),
  FOREIGN KEY (from_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (to_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS throttle (
  k VARCHAR(80) NOT NULL, t BIGINT NOT NULL, KEY idx_k (k, t)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Official account (id 1). Password '!' can never match, so nobody can log in as it.
INSERT IGNORE INTO users (id, handle, name, bio, pass_hash, verified, created)
VALUES (1, 'nawa', 'نوا | Nawa', 'رسمي پاڼه', '!', 1, UNIX_TIMESTAMP() * 1000);
INSERT INTO posts (user_id, text, created)
SELECT 1, 'ښه راغلاست! دا د نوا لومړنی پوسټ دی.', UNIX_TIMESTAMP() * 1000
WHERE NOT EXISTS (SELECT 1 FROM posts WHERE user_id = 1);
