-- Migration 008: Expand course_review_events into full revision & field-diff audit log
ALTER TABLE courses
  ADD COLUMN revision_number INT NOT NULL DEFAULT 1 AFTER status;

ALTER TABLE course_review_events
  MODIFY COLUMN decision ENUM(
    'submitted',
    'edited',
    'resubmitted',
    'approved',
    'needs_revision',
    'rejected',
    'cancelled'
  ) NOT NULL,
  ADD COLUMN revision_number INT NOT NULL DEFAULT 1 AFTER decision,
  ADD COLUMN changes_json JSON NULL AFTER notes;
