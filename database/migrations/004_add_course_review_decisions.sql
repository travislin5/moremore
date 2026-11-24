-- Migration 004: Add 3-way course review decisions (approved / needs_revision / rejected) + review_notes + audit log
ALTER TABLE courses
  MODIFY COLUMN status ENUM(
    'draft',
    'pending_review',
    'needs_revision',
    'published',
    'rejected',
    'cancelled'
  ) NOT NULL DEFAULT 'pending_review',
  ADD COLUMN review_notes TEXT NULL AFTER status;

CREATE TABLE IF NOT EXISTS course_review_events (
    id VARCHAR(36) PRIMARY KEY,
    course_id VARCHAR(36) NOT NULL,
    decision ENUM('approved', 'needs_revision', 'rejected') NOT NULL,
    notes TEXT NULL,
    reviewer_id VARCHAR(36) NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_review_course_time (course_id, created_at),
    CONSTRAINT fk_review_course FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE,
    CONSTRAINT fk_review_reviewer FOREIGN KEY (reviewer_id) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
