-- Afghan Rasanay — signup DOB and account metadata migration (Part 1)
-- Run ONCE after 08_fcm_push_tokens.sql. This preserves existing user data.
SET NAMES utf8mb4;

-- Keep this migration safe for installations where either column was added manually.
SELECT COUNT(*) INTO @has_users_dob
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'users' AND COLUMN_NAME = 'dob';
SET @sql_users_dob = IF(
  @has_users_dob = 0,
  'ALTER TABLE users ADD COLUMN dob DATE NULL AFTER email',
  'SELECT 1'
);
PREPARE stmt_users_dob FROM @sql_users_dob;
EXECUTE stmt_users_dob;
DEALLOCATE PREPARE stmt_users_dob;

SELECT COUNT(*) INTO @has_users_country
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'users' AND COLUMN_NAME = 'country';
SET @sql_users_country = IF(
  @has_users_country = 0,
  'ALTER TABLE users ADD COLUMN country VARCHAR(100) NOT NULL DEFAULT ''افغانستان'' AFTER created',
  'SELECT 1'
);
PREPARE stmt_users_country FROM @sql_users_country;
EXECUTE stmt_users_country;
DEALLOCATE PREPARE stmt_users_country;

-- Legacy rows without a usable timestamp cannot reveal their true historic join date.
-- Such rows receive this migration time; every valid existing created timestamp is preserved.
UPDATE users
SET created = CAST(UNIX_TIMESTAMP(CURRENT_TIMESTAMP(3)) * 1000 AS UNSIGNED)
WHERE created IS NULL OR created <= 0;

UPDATE users
SET country = 'افغانستان'
WHERE country IS NULL OR TRIM(country) = '';