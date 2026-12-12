-- Afghan Rasanay — Migration 14: missing hot-path indexes.
-- Safe to run repeatedly. Earlier hot-table indexes remain unchanged.
SET NAMES utf8mb4;

-- Notification lists and polls filter by recipient and page by notification id.
SELECT COUNT(*) INTO @ar_has_notif_to_id_cols
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = DATABASE()
  AND TABLE_NAME = 'notifications'
  AND COLUMN_NAME IN ('to_id', 'id');
SELECT COUNT(*) INTO @ar_has_notif_to_id_index
FROM INFORMATION_SCHEMA.STATISTICS
WHERE TABLE_SCHEMA = DATABASE()
  AND TABLE_NAME = 'notifications'
  AND INDEX_NAME = 'idx_notifications_to_id_id';
SET @ar_sql_notif_to_id := IF(
  @ar_has_notif_to_id_cols = 2 AND @ar_has_notif_to_id_index = 0,
  'ALTER TABLE notifications ADD INDEX idx_notifications_to_id_id (to_id, id)',
  'SELECT 1'
);
PREPARE ar_stmt_notif_to_id FROM @ar_sql_notif_to_id;
EXECUTE ar_stmt_notif_to_id;
DEALLOCATE PREPARE ar_stmt_notif_to_id;

-- Unread counts and polls use recipient + read state + id.
SELECT COUNT(*) INTO @ar_has_notif_unread_cols
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = DATABASE()
  AND TABLE_NAME = 'notifications'
  AND COLUMN_NAME IN ('to_id', 'is_read', 'id');
SELECT COUNT(*) INTO @ar_has_notif_unread_index
FROM INFORMATION_SCHEMA.STATISTICS
WHERE TABLE_SCHEMA = DATABASE()
  AND TABLE_NAME = 'notifications'
  AND INDEX_NAME = 'idx_notifications_unread_to_id';
SET @ar_sql_notif_unread := IF(
  @ar_has_notif_unread_cols = 3 AND @ar_has_notif_unread_index = 0,
  'ALTER TABLE notifications ADD INDEX idx_notifications_unread_to_id (to_id, is_read, id)',
  'SELECT 1'
);
PREPARE ar_stmt_notif_unread FROM @ar_sql_notif_unread;
EXECUTE ar_stmt_notif_unread;
DEALLOCATE PREPARE ar_stmt_notif_unread;

-- Profile timelines filter by user and sort by created/id.
SELECT COUNT(*) INTO @ar_has_posts_user_created_cols
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='posts'
  AND COLUMN_NAME IN ('user_id','created','id');
SELECT COUNT(*) INTO @ar_has_posts_user_created_index
FROM INFORMATION_SCHEMA.STATISTICS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='posts'
  AND INDEX_NAME='idx_posts_user_created_id';
SET @ar_sql_posts_user_created := IF(
  @ar_has_posts_user_created_cols=3 AND @ar_has_posts_user_created_index=0,
  'ALTER TABLE posts ADD INDEX idx_posts_user_created_id (user_id, created, id)',
  'SELECT 1'
);
PREPARE ar_stmt_posts_user_created FROM @ar_sql_posts_user_created;
EXECUTE ar_stmt_posts_user_created;
DEALLOCATE PREPARE ar_stmt_posts_user_created;

-- Follower pages filter by followee and then read follower ids.
SELECT COUNT(*) INTO @ar_has_follows_reverse_cols
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='follows'
  AND COLUMN_NAME IN ('followee_id','follower_id');
SELECT COUNT(*) INTO @ar_has_follows_reverse_index
FROM INFORMATION_SCHEMA.STATISTICS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='follows'
  AND INDEX_NAME='idx_follows_followee_follower';
SET @ar_sql_follows_reverse := IF(
  @ar_has_follows_reverse_cols=2 AND @ar_has_follows_reverse_index=0,
  'ALTER TABLE follows ADD INDEX idx_follows_followee_follower (followee_id, follower_id)',
  'SELECT 1'
);
PREPARE ar_stmt_follows_reverse FROM @ar_sql_follows_reverse;
EXECUTE ar_stmt_follows_reverse;
DEALLOCATE PREPARE ar_stmt_follows_reverse;

-- Post discussion pages sort comments by id within a post.
SELECT COUNT(*) INTO @ar_has_comments_post_id_cols
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='comments'
  AND COLUMN_NAME IN ('post_id','id');
SELECT COUNT(*) INTO @ar_has_comments_post_id_index
FROM INFORMATION_SCHEMA.STATISTICS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='comments'
  AND INDEX_NAME='idx_comments_post_id_id';
SET @ar_sql_comments_post_id := IF(
  @ar_has_comments_post_id_cols=2 AND @ar_has_comments_post_id_index=0,
  'ALTER TABLE comments ADD INDEX idx_comments_post_id_id (post_id, id)',
  'SELECT 1'
);
PREPARE ar_stmt_comments_post_id FROM @ar_sql_comments_post_id;
EXECUTE ar_stmt_comments_post_id;
DEALLOCATE PREPARE ar_stmt_comments_post_id;

-- Post like counts and per-viewer like checks use post id plus user id.
SELECT COUNT(*) INTO @ar_has_likes_post_user_cols
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='likes'
  AND COLUMN_NAME IN ('post_id','user_id');
SELECT COUNT(*) INTO @ar_has_likes_post_user_index
FROM INFORMATION_SCHEMA.STATISTICS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='likes'
  AND INDEX_NAME='idx_likes_post_id_user_id';
SET @ar_sql_likes_post_user := IF(
  @ar_has_likes_post_user_cols=2 AND @ar_has_likes_post_user_index=0,
  'ALTER TABLE likes ADD INDEX idx_likes_post_id_user_id (post_id, user_id)',
  'SELECT 1'
);
PREPARE ar_stmt_likes_post_user FROM @ar_sql_likes_post_user;
EXECUTE ar_stmt_likes_post_user;
DEALLOCATE PREPARE ar_stmt_likes_post_user;

-- Keep the FCM newest-token lookup indexed; Migration 08 already creates this index.
SELECT COUNT(*) INTO @ar_has_push_token_cols
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='user_push_tokens'
  AND COLUMN_NAME IN ('user_id','updated_at');
SELECT COUNT(*) INTO @ar_has_push_token_index
FROM INFORMATION_SCHEMA.STATISTICS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='user_push_tokens'
  AND INDEX_NAME='idx_user_push_tokens_user_updated';
SET @ar_sql_push_token_index := IF(
  @ar_has_push_token_cols=2 AND @ar_has_push_token_index=0,
  'ALTER TABLE user_push_tokens ADD INDEX idx_user_push_tokens_user_updated (user_id, updated_at)',
  'SELECT 1'
);
PREPARE ar_stmt_push_token_index FROM @ar_sql_push_token_index;
EXECUTE ar_stmt_push_token_index;
DEALLOCATE PREPARE ar_stmt_push_token_index;
