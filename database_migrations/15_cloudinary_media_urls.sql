-- Afghan Rasanay — Migration 15: allow full Cloudinary HTTPS media URLs.
-- Safe to run repeatedly; only VARCHAR columns shorter than 512 are widened.
-- Private verification and payment uploads remain local and are not changed.
SET NAMES utf8mb4;

SELECT COUNT(*) INTO @ar_widen_users_avatar
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='users' AND COLUMN_NAME='avatar'
  AND DATA_TYPE='varchar' AND CHARACTER_MAXIMUM_LENGTH < 512;
SET @ar_sql_users_avatar := IF(@ar_widen_users_avatar=1,
  'ALTER TABLE users MODIFY COLUMN avatar VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL',
  'SELECT 1');
PREPARE ar_stmt_users_avatar FROM @ar_sql_users_avatar;
EXECUTE ar_stmt_users_avatar;
DEALLOCATE PREPARE ar_stmt_users_avatar;

SELECT COUNT(*) INTO @ar_widen_users_cover
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='users' AND COLUMN_NAME='cover'
  AND DATA_TYPE='varchar' AND CHARACTER_MAXIMUM_LENGTH < 512;
SET @ar_sql_users_cover := IF(@ar_widen_users_cover=1,
  'ALTER TABLE users MODIFY COLUMN cover VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL',
  'SELECT 1');
PREPARE ar_stmt_users_cover FROM @ar_sql_users_cover;
EXECUTE ar_stmt_users_cover;
DEALLOCATE PREPARE ar_stmt_users_cover;

SELECT COUNT(*) INTO @ar_widen_posts_img
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='posts' AND COLUMN_NAME='img'
  AND DATA_TYPE='varchar' AND CHARACTER_MAXIMUM_LENGTH < 512;
SET @ar_sql_posts_img := IF(@ar_widen_posts_img=1,
  'ALTER TABLE posts MODIFY COLUMN img VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL',
  'SELECT 1');
PREPARE ar_stmt_posts_img FROM @ar_sql_posts_img;
EXECUTE ar_stmt_posts_img;
DEALLOCATE PREPARE ar_stmt_posts_img;

SELECT COUNT(*) INTO @ar_widen_posts_video
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='posts' AND COLUMN_NAME='video_path'
  AND DATA_TYPE='varchar' AND CHARACTER_MAXIMUM_LENGTH < 512;
SET @ar_sql_posts_video := IF(@ar_widen_posts_video=1,
  'ALTER TABLE posts MODIFY COLUMN video_path VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL',
  'SELECT 1');
PREPARE ar_stmt_posts_video FROM @ar_sql_posts_video;
EXECUTE ar_stmt_posts_video;
DEALLOCATE PREPARE ar_stmt_posts_video;

SELECT COUNT(*) INTO @ar_widen_post_images
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='post_images' AND COLUMN_NAME='image_path'
  AND DATA_TYPE='varchar' AND CHARACTER_MAXIMUM_LENGTH < 512;
SET @ar_sql_post_images := IF(@ar_widen_post_images=1,
  'ALTER TABLE post_images MODIFY COLUMN image_path VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL',
  'SELECT 1');
PREPARE ar_stmt_post_images FROM @ar_sql_post_images;
EXECUTE ar_stmt_post_images;
DEALLOCATE PREPARE ar_stmt_post_images;

SELECT COUNT(*) INTO @ar_widen_stories
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='stories' AND COLUMN_NAME='image_path'
  AND DATA_TYPE='varchar' AND CHARACTER_MAXIMUM_LENGTH < 512;
SET @ar_sql_stories := IF(@ar_widen_stories=1,
  'ALTER TABLE stories MODIFY COLUMN image_path VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NOT NULL',
  'SELECT 1');
PREPARE ar_stmt_stories FROM @ar_sql_stories;
EXECUTE ar_stmt_stories;
DEALLOCATE PREPARE ar_stmt_stories;

SELECT COUNT(*) INTO @ar_widen_ads_image
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='sponsored_ads' AND COLUMN_NAME='image_path'
  AND DATA_TYPE='varchar' AND CHARACTER_MAXIMUM_LENGTH < 512;
SET @ar_sql_ads_image := IF(@ar_widen_ads_image=1,
  'ALTER TABLE sponsored_ads MODIFY COLUMN image_path VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL',
  'SELECT 1');
PREPARE ar_stmt_ads_image FROM @ar_sql_ads_image;
EXECUTE ar_stmt_ads_image;
DEALLOCATE PREPARE ar_stmt_ads_image;
