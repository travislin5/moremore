-- =========================================================
-- Migration 013: Enterprise user_identities table & signup_method
-- =========================================================

SET NAMES utf8mb4;
SET time_zone = '+00:00';

-- 1. Track original signup method for analytics and clear conflict guidance.
ALTER TABLE users
    ADD COLUMN signup_method ENUM('phone', 'google', 'line', 'dev') NOT NULL DEFAULT 'phone' AFTER role;

UPDATE users
SET signup_method = CASE
    WHEN google_id IS NOT NULL THEN 'google'
    WHEN line_id IS NOT NULL THEN 'line'
    WHEN email LIKE '%@seniorcourse.local' THEN 'dev'
    ELSE 'phone'
END;

-- 2. Enterprise 1-to-many identity table (one user can explicitly link multiple methods).
CREATE TABLE IF NOT EXISTS user_identities (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL,
    provider ENUM('google', 'line', 'phone') NOT NULL,
    provider_user_id VARCHAR(255) NOT NULL,
    provider_email VARCHAR(255) NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    last_login_at DATETIME NULL,
    UNIQUE KEY uk_provider_uid (provider, provider_user_id),
    INDEX idx_identity_user (user_id),
    CONSTRAINT fk_identity_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. Backfill existing identities from users table.
INSERT IGNORE INTO user_identities (id, user_id, provider, provider_user_id, provider_email, last_login_at)
SELECT UUID(), id, 'google', google_id, email, updated_at
FROM users
WHERE google_id IS NOT NULL AND google_id <> '';

INSERT IGNORE INTO user_identities (id, user_id, provider, provider_user_id, provider_email, last_login_at)
SELECT UUID(), id, 'line', line_id, email, updated_at
FROM users
WHERE line_id IS NOT NULL AND line_id <> '';

INSERT IGNORE INTO user_identities (id, user_id, provider, provider_user_id, provider_email, last_login_at)
SELECT UUID(), id, 'phone', phone_number, email, updated_at
FROM users
WHERE phone_number IS NOT NULL AND phone_number <> '';
