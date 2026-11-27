-- =========================================================
-- Migration 014: Add optional holiday/skip reason note on course_sessions
-- =========================================================

SET NAMES utf8mb4;
SET time_zone = '+00:00';

ALTER TABLE course_sessions
    ADD COLUMN note VARCHAR(120) NULL AFTER status;
