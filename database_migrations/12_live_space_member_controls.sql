-- Afghan Rasanay — Migration 12: anonymous Space listeners and microphone requests.
-- Additive and safe to run more than once.
SET NAMES utf8mb4;

SET @has_anonymous := (
  SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'live_session_members' AND COLUMN_NAME = 'anonymous'
);
SET @migration_sql := IF(@has_anonymous = 0,
  'ALTER TABLE live_session_members ADD COLUMN anonymous TINYINT(1) NOT NULL DEFAULT 0',
  'SELECT 1'
);
PREPARE migration_stmt FROM @migration_sql;
EXECUTE migration_stmt;
DEALLOCATE PREPARE migration_stmt;

SET @has_mic_requested_at := (
  SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'live_session_members' AND COLUMN_NAME = 'mic_requested_at'
);
SET @migration_sql := IF(@has_mic_requested_at = 0,
  'ALTER TABLE live_session_members ADD COLUMN mic_requested_at BIGINT NULL',
  'SELECT 1'
);
PREPARE migration_stmt FROM @migration_sql;
EXECUTE migration_stmt;
DEALLOCATE PREPARE migration_stmt;

SET @has_space_role := (
  SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'live_session_members' AND COLUMN_NAME = 'space_role'
);
SET @migration_sql := IF(@has_space_role = 0,
  'ALTER TABLE live_session_members ADD COLUMN space_role ENUM(''listener'',''speaker'',''cohost'') NOT NULL DEFAULT ''listener''',
  'SELECT 1'
);
PREPARE migration_stmt FROM @migration_sql;
EXECUTE migration_stmt;
DEALLOCATE PREPARE migration_stmt;
