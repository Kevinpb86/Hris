package main

import (
	"log"

	"hris-backend/internal/server"
)

func main() {
	router, cfg := server.NewRouter()

	log.Printf("HRIS Go API server listening on :%s", cfg.AppPort)
	if err := router.Run(":" + cfg.AppPort); err != nil {
		log.Fatalf("server failed: %v", err)
	}
}
