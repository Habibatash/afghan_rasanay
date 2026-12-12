-- Afghan Rasanay — Migration 13: live Space microphone state.
-- Additive and safe to run more than once.
SET NAMES utf8mb4;

SET @has_mic_enabled := (
  SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE()
    AND TABLE_NAME = 'live_session_members'
    AND COLUMN_NAME = 'mic_enabled'
);
SET @migration_sql := IF(
  @has_mic_enabled = 0,
  'ALTER TABLE live_session_members ADD COLUMN mic_enabled TINYINT(1) NOT NULL DEFAULT 0',
  'SELECT 1'
);
PREPARE migration_stmt FROM @migration_sql;
EXECUTE migration_stmt;
DEALLOCATE PREPARE migration_stmt;
