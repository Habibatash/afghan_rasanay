-- Apply once after 09_signup_dob_country_join_date.sql.
-- Stores the calendar preference chosen by each account.
ALTER TABLE users
  ADD COLUMN calendar VARCHAR(16) NOT NULL DEFAULT 'gregorian';

UPDATE users
SET calendar='gregorian'
WHERE calendar IS NULL OR calendar NOT IN ('shamsi','gregorian','qamari');
