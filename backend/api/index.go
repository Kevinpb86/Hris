package handler

import (
	"net/http"
	"sync"

	"github.com/gin-gonic/gin"
	"hris-backend/internal/server"
)

var (
	once   sync.Once
	router *gin.Engine
)

// Handler is the Vercel Serverless Function entrypoint for the HRIS Go API.
func Handler(w http.ResponseWriter, r *http.Request) {
	once.Do(func() {
		gin.SetMode(gin.ReleaseMode)
		router, _ = server.NewRouter()
	})
	router.ServeHTTP(w, r)
}
