-- افغان رسنۍ — Migration 10 (ADD ONLY): Web calendar preference and 60-second video posts.
-- Run once after 09_join_country_badge_expiry_post_boost.sql. Back up MySQL first.
SET NAMES utf8mb4;

ALTER TABLE users
  ADD COLUMN calendar ENUM('shamsi','gregorian','qamari') NOT NULL DEFAULT 'gregorian' AFTER language;

ALTER TABLE posts
  ADD COLUMN video_path VARCHAR(80) NULL AFTER img,
  ADD COLUMN video_duration SMALLINT UNSIGNED NULL AFTER video_path,
  ADD KEY idx_posts_video (video_path);
