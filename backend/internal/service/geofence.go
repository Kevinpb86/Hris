package service

import (
	"errors"
	"fmt"
	"math"
)

const earthRadiusMeters = 6371000.0

// OfficeGeofenceConfig defines the reference office point and allowed check-in radius.
type OfficeGeofenceConfig struct {
	Name            string
	Latitude        float64
	Longitude       float64
	RadiusMeters    int
	EnforceGeofence bool
}

// GeofenceResult holds the calculated distance and whether check-in is permitted.
type GeofenceResult struct {
	DistanceMeters int
	WithinRadius   bool
	LocationReady  bool
}

var (
	ErrLocationRequired = errors.New("lokasi GPS wajib diaktifkan untuk absensi")
	ErrInvalidCoords    = errors.New("koordinat GPS tidak valid")
	ErrOutsideGeofence  = errors.New("lokasi Anda berada di luar radius kantor yang diizinkan")
)

// CalculateDistanceMeters computes the great-circle distance in meters
// between two WGS84 coordinates using the Haversine formula.
func CalculateDistanceMeters(lat1, lng1, lat2, lng2 float64) float64 {
	toRad := math.Pi / 180.0
	dLat := (lat2 - lat1) * toRad
	dLng := (lng2 - lng1) * toRad

	rLat1 := lat1 * toRad
	rLat2 := lat2 * toRad

	a := math.Sin(dLat/2)*math.Sin(dLat/2) +
		math.Cos(rLat1)*math.Cos(rLat2)*math.Sin(dLng/2)*math.Sin(dLng/2)
	c := 2 * math.Atan2(math.Sqrt(a), math.Sqrt(1-a))

	return earthRadiusMeters * c
}

// ValidateCoordinates verifies that latitude and longitude fall in valid WGS84 bounds.
func ValidateCoordinates(lat, lng float64) bool {
	if math.IsNaN(lat) || math.IsNaN(lng) {
		return false
	}
	return lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180
}

// ValidateGeofence evaluates whether a clock-in location satisfies the active office radius.
func ValidateGeofence(lat, lng *float64, office OfficeGeofenceConfig) (GeofenceResult, error) {
	if lat == nil || lng == nil {
		if office.EnforceGeofence {
			return GeofenceResult{LocationReady: false}, ErrLocationRequired
		}
		return GeofenceResult{WithinRadius: true, LocationReady: false}, nil
	}

	if !ValidateCoordinates(*lat, *lng) {
		return GeofenceResult{LocationReady: false}, ErrInvalidCoords
	}

	distFloat := CalculateDistanceMeters(*lat, *lng, office.Latitude, office.Longitude)
	distMeters := int(math.Round(distFloat))
	within := distMeters <= office.RadiusMeters

	res := GeofenceResult{
		DistanceMeters: distMeters,
		WithinRadius:   within,
		LocationReady:  true,
	}

	if office.EnforceGeofence && !within {
		return res, fmt.Errorf("%w: jarak %d m dari %s (maksimal %d m)", ErrOutsideGeofence, distMeters, office.Name, office.RadiusMeters)
	}

	return res, nil
}
