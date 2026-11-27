package main

import (
	"log"

	"hris-backend/internal/config"
	"hris-backend/internal/database"
	"hris-backend/internal/seed"
)

func main() {
	cfg := config.Load()
	db, err := database.NewMySQL(cfg.DBDSN)
	if err != nil {
		log.Fatalf("failed to connect database: %v", err)
	}

	if err := seed.Run(db); err != nil {
		log.Fatalf("failed to seed database: %v", err)
	}
	log.Println("HRIS seed completed successfully")
}
