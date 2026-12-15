-- Nawa rebrand and account/privacy/search parity.
-- InfinityFree-safe additive MariaDB migration. Existing user IDs remain unchanged.

ALTER TABLE users
    ADD COLUMN IF NOT EXISTS deactivated_at BIGINT NULL DEFAULT NULL,
    ADD COLUMN IF NOT EXISTS phone_number VARCHAR(32) NULL,
    ADD COLUMN IF NOT EXISTS phone_verified TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS notif_mute_unfollowed TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS notif_mute_not_following_back TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS notif_mute_new_accounts TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS notif_mute_default_avatar TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS notif_mute_unconfirmed_email TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS notif_mute_unconfirmed_phone TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS discoverable_by_email TINYINT(1) NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS discoverable_by_phone TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS data_sharing TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS personalization TINYINT(1) NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS read_receipts TINYINT(1) NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS chat_data_quality VARCHAR(16) NOT NULL DEFAULT 'auto',
    ADD COLUMN IF NOT EXISTS chat_debug_logs TINYINT(1) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS content_languages VARCHAR(255) NOT NULL DEFAULT '["ps","fa","en"]';

CREATE TABLE IF NOT EXISTS post_relevance_feedback (
    user_id INT UNSIGNED NOT NULL,
    post_id INT UNSIGNED NOT NULL,
    relevant TINYINT(1) NOT NULL,
    created BIGINT NOT NULL,
    PRIMARY KEY (user_id, post_id),
    KEY idx_post_relevance_post (post_id),
    KEY idx_post_relevance_created (created)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

UPDATE users AS official
LEFT JOIN users AS taken
    ON taken.handle = 'nawa' AND taken.id <> official.id
SET official.name = 'نوا | Nawa',
    official.handle = IF(taken.id IS NULL, 'nawa', official.handle),
    official.avatar = 'https://afghanrasanay.kesug.com/assets/nawa_logo.png'
WHERE official.handle IN ('afghanrasanay', 'afghan_rasanay')
   OR (official.verified = 1 AND official.name IN ('افغان رسنۍ', 'Afghan Rasanay'))
   OR (official.handle = 'nawa' AND (official.verified = 1 OR official.name = 'نوا | Nawa'));
