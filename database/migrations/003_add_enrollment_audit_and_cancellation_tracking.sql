-- Migration 003: Add cancelled_at tracking and immutable enrollment_events audit log
ALTER TABLE enrollments
  ADD COLUMN cancelled_at DATETIME NULL AFTER enrolled_at,
  ADD INDEX idx_enroll_course_status_time (course_id, status, enrolled_at);

CREATE TABLE IF NOT EXISTS enrollment_events (
    id VARCHAR(36) PRIMARY KEY,
    enrollment_id VARCHAR(36) NOT NULL,
    course_id VARCHAR(36) NOT NULL,
    user_id VARCHAR(36) NOT NULL,
    action ENUM('enrolled', 'cancelled', 're_enrolled') NOT NULL,
    actor_user_id VARCHAR(36) NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_events_course_time (course_id, created_at),
    INDEX idx_events_user_time (user_id, created_at),
    INDEX idx_events_enrollment (enrollment_id),
    CONSTRAINT fk_event_enrollment FOREIGN KEY (enrollment_id) REFERENCES enrollments(id) ON DELETE CASCADE,
    CONSTRAINT fk_event_course FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE,
    CONSTRAINT fk_event_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_event_actor FOREIGN KEY (actor_user_id) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
