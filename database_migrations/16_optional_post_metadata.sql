-- Migration 16: Optional X-style post metadata (safe to execute repeatedly).
-- All columns are nullable so existing posts and standard post creation remain valid.

SET @migration16_sql = IF(
  (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'posts' AND COLUMN_NAME = 'reply_policy') = 0,
  'ALTER TABLE posts ADD COLUMN reply_policy VARCHAR(20) NULL DEFAULT NULL',
  'SELECT 1'
);
PREPARE migration16_stmt FROM @migration16_sql;
EXECUTE migration16_stmt;
DEALLOCATE PREPARE migration16_stmt;

SET @migration16_sql = IF(
  (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'posts' AND COLUMN_NAME = 'location_name') = 0,
  'ALTER TABLE posts ADD COLUMN location_name VARCHAR(120) NULL DEFAULT NULL',
  'SELECT 1'
);
PREPARE migration16_stmt FROM @migration16_sql;
EXECUTE migration16_stmt;
DEALLOCATE PREPARE migration16_stmt;

SET @migration16_sql = IF(
  (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'posts' AND COLUMN_NAME = 'tagged_user_ids') = 0,
  'ALTER TABLE posts ADD COLUMN tagged_user_ids TEXT NULL',
  'SELECT 1'
);
PREPARE migration16_stmt FROM @migration16_sql;
EXECUTE migration16_stmt;
DEALLOCATE PREPARE migration16_stmt;

SET @migration16_sql = IF(
  (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'posts' AND COLUMN_NAME = 'content_disclosure') = 0,
  'ALTER TABLE posts ADD COLUMN content_disclosure TEXT NULL',
  'SELECT 1'
);
PREPARE migration16_stmt FROM @migration16_sql;
EXECUTE migration16_stmt;
DEALLOCATE PREPARE migration16_stmt;

SET @migration16_sql = IF(
  (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'posts' AND COLUMN_NAME = 'alt_text') = 0,
  'ALTER TABLE posts ADD COLUMN alt_text TEXT NULL',
  'SELECT 1'
);
PREPARE migration16_stmt FROM @migration16_sql;
EXECUTE migration16_stmt;
DEALLOCATE PREPARE migration16_stmt;
