-- Migration 001: Rename users.role ENUM value 'senior' -> 'user'
ALTER TABLE users
  MODIFY COLUMN role ENUM('senior', 'user', 'vendor_admin') NOT NULL DEFAULT 'user';

UPDATE users
SET role = 'user'
WHERE role = 'senior';

ALTER TABLE users
  MODIFY COLUMN role ENUM('user', 'vendor_admin') NOT NULL DEFAULT 'user';
