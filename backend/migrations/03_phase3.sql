-- افغان رسنۍ — د درېیم پړاو اضافه‌کوونکې مهاجرت
-- دا مهاجرت د لومړي او دویم پړاو تر migration.sql وروسته یوازې یو ځل اجرا کړئ.
-- موجود جدولونه/معلومات نه ړنګوي او د پخوانیو لارو نومونه نه بدلوي.
SET NAMES utf8mb4;

ALTER TABLE notifications
  MODIFY COLUMN type ENUM('like','follow','reply','welcome','message','moderation','verification','mention') NOT NULL,
  ADD COLUMN is_read TINYINT(1) NOT NULL DEFAULT 0 AFTER detail,
  ADD KEY idx_notifications_unread (to_id,is_read,created,id);

ALTER TABLE posts
  ADD COLUMN edited BIGINT NULL AFTER created,
  ADD COLUMN is_pinned TINYINT(1) NOT NULL DEFAULT 0 AFTER edited,
  ADD COLUMN quote_post_id INT UNSIGNED NULL AFTER is_pinned,
  ADD KEY idx_posts_user_pinned (user_id,is_pinned,created,id),
  ADD KEY idx_posts_quote (quote_post_id),
  ADD CONSTRAINT fk_posts_quote FOREIGN KEY (quote_post_id) REFERENCES posts(id) ON DELETE SET NULL;

ALTER TABLE comments
  ADD COLUMN parent_id INT UNSIGNED NULL AFTER post_id,
  ADD COLUMN edited BIGINT NULL AFTER created,
  ADD KEY idx_comments_parent (parent_id,id),
  ADD CONSTRAINT fk_comments_parent FOREIGN KEY (parent_id) REFERENCES comments(id) ON DELETE CASCADE;

ALTER TABLE messages
  ADD COLUMN read_at BIGINT NULL AFTER created,
  ADD COLUMN is_deleted TINYINT(1) NOT NULL DEFAULT 0 AFTER read_at,
  ADD KEY idx_messages_unread (to_id,read_at,id);

CREATE TABLE IF NOT EXISTS post_images (
  id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  post_id INT UNSIGNED NOT NULL,
  image_path VARCHAR(80) NOT NULL,
  sort_order TINYINT UNSIGNED NOT NULL DEFAULT 0,
  created BIGINT NOT NULL,
  UNIQUE KEY uq_post_image_order (post_id,sort_order),
  KEY idx_post_images_post (post_id,id),
  CONSTRAINT fk_post_images_post FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS post_hashtags (
  tag VARCHAR(80) NOT NULL,
  post_id INT UNSIGNED NOT NULL,
  user_id INT UNSIGNED NOT NULL,
  created BIGINT NOT NULL,
  PRIMARY KEY (tag,post_id),
  KEY idx_post_hashtags_trending (created,tag),
  KEY idx_post_hashtags_post (post_id),
  CONSTRAINT fk_post_hashtags_post FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE,
  CONSTRAINT fk_post_hashtags_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS stories (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id INT UNSIGNED NOT NULL,
  image_path VARCHAR(80) NOT NULL,
  created BIGINT NOT NULL,
  KEY idx_stories_recent (created,user_id,id),
  KEY idx_stories_user_recent (user_id,created,id),
  CONSTRAINT fk_stories_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- زړې خبرتیاوې په لوستلو شوې نښه نه اړوو؛ نوې خبرتیاوې له دې وروسته نه لوستل شوې وي.
