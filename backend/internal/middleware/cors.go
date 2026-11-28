package middleware

import (
	"net/http"
	"strings"

	"github.com/gin-gonic/gin"
)

// CORS configures Cross-Origin Resource Sharing headers for Next.js and Flutter Web.
func CORS(allowedOrigin string) gin.HandlerFunc {
	allowedList := parseAllowedOrigins(allowedOrigin)
	allowAnyLocalhost := containsLocalhostOrigin(allowedList)

	return func(c *gin.Context) {
		origin := c.GetHeader("Origin")
		if origin != "" {
			if isOriginAllowed(origin, allowedList, allowAnyLocalhost) {
				c.Header("Access-Control-Allow-Origin", origin)
			} else if len(allowedList) > 0 && allowedList[0] != "*" {
				c.Header("Access-Control-Allow-Origin", allowedList[0])
			}
			c.Header("Vary", "Origin")
		}
		c.Header("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS")
		c.Header("Access-Control-Allow-Headers", "Origin, Content-Type, Accept, Authorization")
		c.Header("Access-Control-Allow-Credentials", "true")
		c.Header("Access-Control-Max-Age", "43200")

		if c.Request.Method == http.MethodOptions {
			c.AbortWithStatus(http.StatusNoContent)
			return
		}
		c.Next()
	}
}

func parseAllowedOrigins(raw string) []string {
	parts := strings.Split(raw, ",")
	out := make([]string, 0, len(parts))
	for _, p := range parts {
		trimmed := strings.TrimSpace(p)
		if trimmed != "" {
			out = append(out, trimmed)
		}
	}
	return out
}

func containsLocalhostOrigin(origins []string) bool {
	for _, o := range origins {
		if strings.HasPrefix(o, "http://localhost") || strings.HasPrefix(o, "http://127.0.0.1") {
			return true
		}
	}
	return false
}

func isOriginAllowed(origin string, allowed []string, allowLocalhost bool) bool {
	for _, a := range allowed {
		if a == "*" || a == origin {
			return true
		}
	}
	if allowLocalhost && (origin == "http://localhost" ||
		strings.HasPrefix(origin, "http://localhost:") ||
		origin == "http://127.0.0.1" ||
		strings.HasPrefix(origin, "http://127.0.0.1:")) {
		return true
	}
	return false
}
