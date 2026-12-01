-- =========================================================
-- Migration 015: Add is_featured flag for editorial course ranking
-- =========================================================

SET NAMES utf8mb4;
SET time_zone = '+00:00';

ALTER TABLE courses
    ADD COLUMN is_featured BOOLEAN NOT NULL DEFAULT FALSE AFTER price_twd,
    ADD INDEX idx_status_featured_start (status, is_featured, start_time);
