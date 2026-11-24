-- =========================================================
-- Migration 010: Store first_name and last_name separately on users
-- =========================================================

SET NAMES utf8mb4;
SET time_zone = '+00:00';

ALTER TABLE users
    ADD COLUMN first_name VARCHAR(50) NULL AFTER display_name,
    ADD COLUMN last_name VARCHAR(50) NULL AFTER first_name;
