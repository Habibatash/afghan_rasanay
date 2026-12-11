-- Afghan Rasanay — Migration 10 (ADD ONLY): web calendar preference and video indexes.
-- Run once after 09_signup_dob_country_join_date.sql (and after earlier core/video migrations).
-- Existing video_path/video_duration columns from migration 06 are preserved; duplicate columns are not added.
SET NAMES utf8mb4;

-- Add the calendar preference only when missing.
SELECT COUNT(*) INTO @has_users_calendar
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = DATABASE()
  AND TABLE_NAME = 'users'
  AND COLUMN_NAME = 'calendar';
SET @sql_users_calendar = IF(
  @has_users_calendar = 0,
  'ALTER TABLE users ADD COLUMN calendar ENUM(\'shamsi\',\'gregorian\',\'qamari\') NOT NULL DEFAULT \'gregorian\' AFTER language',
  'SELECT 1'
);
PREPARE stmt_users_calendar FROM @sql_users_calendar;
EXECUTE stmt_users_calendar;
DEALLOCATE PREPARE stmt_users_calendar;

-- Older installations may not have run migration 06; add video columns only if absent.
SELECT COUNT(*) INTO @has_posts_video_path
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = DATABASE()
  AND TABLE_NAME = 'posts'
  AND COLUMN_NAME = 'video_path';
SET @sql_posts_video_path = IF(
  @has_posts_video_path = 0,
  'ALTER TABLE posts ADD COLUMN video_path VARCHAR(120) NULL AFTER img',
  'SELECT 1'
);
PREPARE stmt_posts_video_path FROM @sql_posts_video_path;
EXECUTE stmt_posts_video_path;
DEALLOCATE PREPARE stmt_posts_video_path;

SELECT COUNT(*) INTO @has_posts_video_duration
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = DATABASE()
  AND TABLE_NAME = 'posts'
  AND COLUMN_NAME = 'video_duration';
SET @sql_posts_video_duration = IF(
  @has_posts_video_duration = 0,
  'ALTER TABLE posts ADD COLUMN video_duration SMALLINT UNSIGNED NULL AFTER video_path',
  'SELECT 1'
);
PREPARE stmt_posts_video_duration FROM @sql_posts_video_duration;
EXECUTE stmt_posts_video_duration;
DEALLOCATE PREPARE stmt_posts_video_duration;

-- Add a video lookup index only if not already present.
SELECT COUNT(*) INTO @has_posts_video_index
FROM INFORMATION_SCHEMA.STATISTICS
WHERE TABLE_SCHEMA = DATABASE()
  AND TABLE_NAME = 'posts'
  AND INDEX_NAME = 'idx_posts_video';
SET @sql_posts_video_index = IF(
  @has_posts_video_index = 0,
  'ALTER TABLE posts ADD KEY idx_posts_video (video_path)',
  'SELECT 1'
);
PREPARE stmt_posts_video_index FROM @sql_posts_video_index;
EXECUTE stmt_posts_video_index;
DEALLOCATE PREPARE stmt_posts_video_index;
