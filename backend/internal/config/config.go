package config

import (
	"os"
	"strconv"

	"github.com/joho/godotenv"
)

// Config holds runtime configuration loaded from environment variables.
type Config struct {
	AppPort           string
	DBDSN             string
	JWTSecret         string
	JWTExpiresHours   int
	CORSAllowedOrigin string
}

// Load reads .env (if present) and resolves application defaults.
func Load() *Config {
	_ = godotenv.Load()

	expHours, err := strconv.Atoi(getEnv("JWT_EXPIRES_HOURS", "24"))
	if err != nil || expHours <= 0 {
		expHours = 24
	}

	appPort := getEnv("APP_PORT", "")
	if appPort == "" {
		appPort = getEnv("PORT", "8080")
	}

	dbDSN := getEnv("DB_DSN", "")
	if dbDSN == "" {
		dbDSN = getEnv("DATABASE_URL", "")
	}
	if dbDSN == "" {
		dbDSN = getEnv("POSTGRES_URL", "root:@tcp(127.0.0.1:3306)/hris_db?charset=utf8mb4&parseTime=True&loc=Local")
	}

	return &Config{
		AppPort:           appPort,
		DBDSN:             dbDSN,
		JWTSecret:         getEnv("JWT_SECRET", "dev-hris-local-jwt-secret-key-2026"),
		JWTExpiresHours:   expHours,
		CORSAllowedOrigin: getEnv("CORS_ALLOWED_ORIGIN", "http://localhost:3000"),
	}
}

func getEnv(key, fallback string) string {
	if val := os.Getenv(key); val != "" {
		return val
	}
	return fallback
}
