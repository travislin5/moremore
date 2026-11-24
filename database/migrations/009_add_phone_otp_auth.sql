-- =========================================================
-- Migration 009: Phone + Name OTP Authentication for Seniors
-- =========================================================

SET NAMES utf8mb4;
SET time_zone = '+00:00';

-- Allow phone-only senior accounts without requiring an email address.
ALTER TABLE users
    MODIFY COLUMN email VARCHAR(255) NULL;

-- Ensure each normalized phone number belongs to one unique account.
ALTER TABLE users
    ADD UNIQUE KEY uk_users_phone (phone_number);

-- Store hashed 6-digit SMS OTP codes with expiration, attempt limits, and single-use tracking.
CREATE TABLE IF NOT EXISTS phone_otp_codes (
    id VARCHAR(36) PRIMARY KEY,
    phone_number VARCHAR(30) NOT NULL,
    code_hash VARCHAR(64) NOT NULL,
    attempts INT NOT NULL DEFAULT 0,
    expires_at DATETIME NOT NULL,
    consumed_at DATETIME NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_otp_phone_created (phone_number, created_at),
    INDEX idx_otp_phone_expires (phone_number, expires_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
