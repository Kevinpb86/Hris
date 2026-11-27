package service

import (
	"errors"
	"math"
	"testing"
)

func TestCalculateDistanceMeters(t *testing.T) {
	// Same point -> 0m
	if d := CalculateDistanceMeters(-6.208763, 106.845599, -6.208763, 106.845599); d != 0 {
		t.Fatalf("expected 0m for identical coords, got %.2f", d)
	}

	// ~111m per 0.001 degree latitude
	d := CalculateDistanceMeters(-6.208763, 106.845599, -6.209763, 106.845599)
	if math.Abs(d-111.19) > 2.0 {
		t.Fatalf("expected ~111.19m, got %.2f", d)
	}
}

func TestValidateGeofence(t *testing.T) {
	office := OfficeGeofenceConfig{
		Name:            "Kantor Pusat",
		Latitude:        -6.208763,
		Longitude:       106.845599,
		RadiusMeters:    200,
		EnforceGeofence: true,
	}

	// Missing coordinates when enforced -> ErrLocationRequired
	if _, err := ValidateGeofence(nil, nil, office); !errors.Is(err, ErrLocationRequired) {
		t.Fatalf("expected ErrLocationRequired, got %v", err)
	}

	// Invalid coordinates -> ErrInvalidCoords
	badLat := 120.0
	lng := 106.845599
	if _, err := ValidateGeofence(&badLat, &lng, office); !errors.Is(err, ErrInvalidCoords) {
		t.Fatalf("expected ErrInvalidCoords, got %v", err)
	}

	// Within 200m (~111m away) -> allowed
	nearLat := -6.209763
	resNear, err := ValidateGeofence(&nearLat, &lng, office)
	if err != nil {
		t.Fatalf("expected inside geofence, got err: %v", err)
	}
	if !resNear.WithinRadius || resNear.DistanceMeters > 200 {
		t.Fatalf("unexpected near result: %+v", resNear)
	}

	// Outside 200m (~1.11km away) -> ErrOutsideGeofence
	farLat := -6.218763
	resFar, err := ValidateGeofence(&farLat, &lng, office)
	if !errors.Is(err, ErrOutsideGeofence) {
		t.Fatalf("expected ErrOutsideGeofence, got %v", err)
	}
	if resFar.WithinRadius || resFar.DistanceMeters < 1000 {
		t.Fatalf("unexpected far result: %+v", resFar)
	}

	// Flexible mode (enforce = false) allows clock-in even outside radius
	office.EnforceGeofence = false
	resFlex, err := ValidateGeofence(&farLat, &lng, office)
	if err != nil {
		t.Fatalf("expected flexible mode to allow check-in, got %v", err)
	}
	if resFlex.WithinRadius {
		t.Fatalf("expected WithinRadius=false for far location even when not enforced")
	}
}
