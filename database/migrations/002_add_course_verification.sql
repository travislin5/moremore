-- Migration 002: Add course verification workflow ('pending_review', audit columns)
ALTER TABLE courses
  MODIFY COLUMN status ENUM('draft', 'pending_review', 'published', 'cancelled')
  NOT NULL DEFAULT 'pending_review';

ALTER TABLE courses
  ADD COLUMN created_by VARCHAR(36) NULL AFTER status,
  ADD COLUMN verified_by VARCHAR(36) NULL AFTER created_by,
  ADD COLUMN verified_at DATETIME NULL AFTER verified_by;

ALTER TABLE courses
  ADD CONSTRAINT fk_course_created_by
    FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL,
  ADD CONSTRAINT fk_course_verified_by
    FOREIGN KEY (verified_by) REFERENCES users(id) ON DELETE SET NULL;

UPDATE courses
SET verified_at = created_at
WHERE status = 'published' AND verified_at IS NULL;
