-- Afghan Rasanay / Nawa — Migration 24: Cloudinary DM audio URLs.
-- New voice messages are stored in Cloudinary; messages.audio_url stores only
-- the HTTPS object URL. Existing legacy uploads/audio paths remain readable.
SET NAMES utf8mb4;

SELECT COUNT(*) INTO @ar_widen_messages_audio_url
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='messages' AND COLUMN_NAME='audio_url'
  AND DATA_TYPE='varchar' AND CHARACTER_MAXIMUM_LENGTH < 512;

SET @ar_sql_messages_audio_url := IF(@ar_widen_messages_audio_url=1,
  'ALTER TABLE messages MODIFY COLUMN audio_url VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL',
  'SELECT 1');
PREPARE ar_stmt_messages_audio_url FROM @ar_sql_messages_audio_url;
EXECUTE ar_stmt_messages_audio_url;
DEALLOCATE PREPARE ar_stmt_messages_audio_url;

SELECT COUNT(*) INTO @ar_widen_organizations_logo
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='organizations' AND COLUMN_NAME='logo_path'
  AND DATA_TYPE='varchar' AND CHARACTER_MAXIMUM_LENGTH < 512;

SET @ar_sql_organizations_logo := IF(@ar_widen_organizations_logo=1,
  'ALTER TABLE organizations MODIFY COLUMN logo_path VARCHAR(512) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL',
  'SELECT 1');
PREPARE ar_stmt_organizations_logo FROM @ar_sql_organizations_logo;
EXECUTE ar_stmt_organizations_logo;
DEALLOCATE PREPARE ar_stmt_organizations_logo;
