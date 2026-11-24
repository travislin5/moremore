-- Migration 005: Add attendance check-in tracking & audit actions
ALTER TABLE enrollments
  ADD COLUMN attendance_status ENUM('pending', 'attended', 'no_show')
    NOT NULL DEFAULT 'pending' AFTER status,
  ADD COLUMN attended_at DATETIME NULL AFTER cancelled_at,
  ADD COLUMN checked_in_by VARCHAR(36) NULL AFTER attended_at,
  ADD CONSTRAINT fk_enroll_checked_in_by
    FOREIGN KEY (checked_in_by) REFERENCES users(id) ON DELETE SET NULL;

ALTER TABLE enrollment_events
  MODIFY COLUMN action ENUM(
    'enrolled',
    'cancelled',
    're_enrolled',
    'checked_in',
    'marked_no_show',
    'attendance_reset'
  ) NOT NULL;
