-- Migration 006: Add integer course fee (price_twd, 0 = Free)
ALTER TABLE courses
  ADD COLUMN price_twd INT NOT NULL DEFAULT 0 AFTER enrolled_count,
  ADD CONSTRAINT chk_courses_price CHECK (price_twd >= 0);
