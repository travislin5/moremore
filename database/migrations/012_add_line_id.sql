-- =========================================================
-- Migration 012: Add LINE Login user identifier (line_id)
-- =========================================================

SET NAMES utf8mb4;
SET time_zone = '+00:00';

ALTER TABLE users
    ADD COLUMN line_id VARCHAR(255) UNIQUE NULL AFTER google_id;
