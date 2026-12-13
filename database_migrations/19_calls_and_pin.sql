-- Idempotent. DM PIN already exists (getDmPinHash/setDmPinHash).
CREATE TABLE IF NOT EXISTS dm_calls (
  id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  caller_id INT NOT NULL,
  callee_id INT NOT NULL,
  kind VARCHAR(5) NOT NULL,
  status VARCHAR(8) NOT NULL DEFAULT 'ringing',
  created BIGINT NOT NULL,
  KEY idx_dm_calls_callee (callee_id, status, created)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
