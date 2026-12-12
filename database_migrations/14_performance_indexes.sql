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
