-- =========================================================
-- Migration 011: Record Taiwan PDPA privacy consent on users
-- =========================================================

SET NAMES utf8mb4;
SET time_zone = '+00:00';

ALTER TABLE users
    ADD COLUMN privacy_accepted_at DATETIME NULL AFTER role,
    ADD COLUMN privacy_policy_version VARCHAR(32) NULL AFTER privacy_accepted_at;
