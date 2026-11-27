-- Add office_locations table and geofence distance tracking on attendances

CREATE TABLE IF NOT EXISTS office_locations (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(120) NOT NULL,
    address VARCHAR(255) NULL,
    latitude DECIMAL(10, 7) NOT NULL,
    longitude DECIMAL(10, 7) NOT NULL,
    radius_meters INT NOT NULL DEFAULT 200,
    enforce_geofence TINYINT(1) NOT NULL DEFAULT 1,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

ALTER TABLE attendances
    ADD COLUMN office_location_id BIGINT UNSIGNED NULL AFTER shift_id,
    ADD COLUMN clock_in_distance_meters INT NULL AFTER clock_in_lng,
    ADD CONSTRAINT fk_attendances_office_location
        FOREIGN KEY (office_location_id) REFERENCES office_locations (id)
        ON DELETE SET NULL ON UPDATE CASCADE;
