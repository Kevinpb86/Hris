-- Revert office_locations and attendance geofence columns

ALTER TABLE attendances
    DROP FOREIGN KEY fk_attendances_office_location,
    DROP COLUMN clock_in_distance_meters,
    DROP COLUMN office_location_id;

DROP TABLE IF EXISTS office_locations;
