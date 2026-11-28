-- Revert ESS features migration

DROP TABLE IF EXISTS holidays;
DROP TABLE IF EXISTS announcements;
DROP TABLE IF EXISTS attendance_corrections;
DROP TABLE IF EXISTS overtime_requests;

ALTER TABLE approvals
    MODIFY COLUMN entity_type ENUM('leave_request', 'payroll_period', 'overtime') NOT NULL;

ALTER TABLE attendances
    DROP COLUMN clock_in_photo_url;
