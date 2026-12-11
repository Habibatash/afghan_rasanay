-- Afghan Rasanay — PART 1 video/reels and report-preview migration
-- Run AFTER 01_phase1.sql through 05_long_posts.sql on the production database.
SET NAMES utf8mb4;

ALTER TABLE posts
  ADD COLUMN video_path VARCHAR(120) NULL AFTER img,
  ADD COLUMN video_duration SMALLINT UNSIGNED NULL AFTER video_path,
  ADD KEY idx_posts_video_created (video_path, created);

CREATE TABLE IF NOT EXISTS reels (
  post_id INT UNSIGNED NOT NULL PRIMARY KEY,
  user_id INT UNSIGNED NOT NULL,
  created BIGINT NOT NULL,
  KEY idx_reels_feed (created, post_id),
  KEY idx_reels_user (user_id, created),
  CONSTRAINT fk_reels_post FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE,
  CONSTRAINT fk_reels_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

ALTER TABLE reports
  ADD COLUMN impersonated_user_id INT UNSIGNED NULL AFTER target_id,
  ADD KEY idx_reports_impersonated_user (impersonated_user_id),
  ADD CONSTRAINT fk_reports_impersonated_user FOREIGN KEY (impersonated_user_id)
    REFERENCES users(id) ON DELETE SET NULL;
