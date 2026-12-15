-- Migration 23: accelerate per-account relevance-feedback ranking.
-- Safe to re-run on InfinityFree-compatible MariaDB.
SET NAMES utf8mb4;

SELECT COUNT(*) INTO @ar_relevance_feedback_cols
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = DATABASE()
  AND TABLE_NAME = 'post_relevance_feedback'
  AND COLUMN_NAME IN ('user_id', 'created', 'post_id');

SELECT COUNT(*) INTO @ar_relevance_feedback_index
FROM INFORMATION_SCHEMA.STATISTICS
WHERE TABLE_SCHEMA = DATABASE()
  AND TABLE_NAME = 'post_relevance_feedback'
  AND INDEX_NAME = 'idx_post_relevance_user_created';

SET @ar_sql_relevance_feedback_index := IF(
  @ar_relevance_feedback_cols = 3 AND @ar_relevance_feedback_index = 0,
  'ALTER TABLE post_relevance_feedback ADD INDEX idx_post_relevance_user_created (user_id, created, post_id)',
  'SELECT 1'
);
PREPARE ar_stmt_relevance_feedback_index FROM @ar_sql_relevance_feedback_index;
EXECUTE ar_stmt_relevance_feedback_index;
DEALLOCATE PREPARE ar_stmt_relevance_feedback_index;
