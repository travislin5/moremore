-- Migration 007: Support seasonal recurring courses + course_sessions schedule table
ALTER TABLE courses
  ADD COLUMN schedule_type ENUM('single', 'recurring')
    NOT NULL DEFAULT 'single' AFTER end_time,
  ADD COLUMN recurrence_days VARCHAR(30) NULL AFTER schedule_type,
  ADD COLUMN series_end_date DATE NULL AFTER recurrence_days,
  ADD COLUMN total_sessions INT NOT NULL DEFAULT 1 AFTER series_end_date,
  ADD CONSTRAINT chk_courses_sessions CHECK (total_sessions > 0);

CREATE TABLE IF NOT EXISTS course_sessions (
    id VARCHAR(36) PRIMARY KEY,
    course_id VARCHAR(36) NOT NULL,
    session_number INT NOT NULL,
    start_time DATETIME NOT NULL,
    end_time DATETIME NOT NULL,
    status ENUM('scheduled', 'cancelled') NOT NULL DEFAULT 'scheduled',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uk_course_session_num (course_id, session_number),
    INDEX idx_session_course_start (course_id, start_time),
    CONSTRAINT fk_session_course FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Backfill 1 session row for existing one-time courses
INSERT IGNORE INTO course_sessions (id, course_id, session_number, start_time, end_time, status)
SELECT UUID(), id, 1, start_time, end_time,
       CASE WHEN status = 'cancelled' THEN 'cancelled' ELSE 'scheduled' END
FROM courses;
