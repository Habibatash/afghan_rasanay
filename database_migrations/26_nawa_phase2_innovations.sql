-- Batch 1: post topics. A separate table avoids ALTER TABLE, so re-importing is safe.
CREATE TABLE IF NOT EXISTS nawa_post_topics (
  post_id INT UNSIGNED NOT NULL PRIMARY KEY,
  topic VARCHAR(8) NOT NULL,
  KEY idx_nawa_topic (topic, post_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Keep topic selections attached to scheduled posts until they are published.
CREATE TABLE IF NOT EXISTS nawa_scheduled_post_topics (
  scheduled_post_id BIGINT UNSIGNED NOT NULL PRIMARY KEY,
  topic VARCHAR(8) NOT NULL,
  KEY idx_nawa_scheduled_topic (topic, scheduled_post_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
