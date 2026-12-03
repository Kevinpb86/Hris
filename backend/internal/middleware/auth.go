package middleware

import (
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/golang-jwt/jwt/v5"
	"gorm.io/gorm"
	"hris-backend/internal/model"
)

const (
	ContextUserIDKey     = "user_id"
	ContextEmployeeIDKey = "employee_id"
	ContextEmailKey      = "email"
	ContextRoleKey       = "role"
	ContextSessionIDKey  = "session_id"
)

// Claims defines the JWT payload stored for authenticated HRIS users.
type Claims struct {
	UserID     uint64  `json:"user_id"`
	EmployeeID *uint64 `json:"employee_id,omitempty"`
	Email      string  `json:"email"`
	Role       string  `json:"role"`
	SessionID  string  `json:"sid,omitempty"`
	jwt.RegisteredClaims
}

// GenerateToken creates a signed HS256 JWT token for an authenticated user.
func GenerateToken(secret string, expiresHours int, userID uint64, employeeID *uint64, email, role string) (string, error) {
	return GenerateSessionToken(secret, expiresHours, userID, employeeID, email, role, "")
}

// GenerateSessionToken creates a signed HS256 JWT token bound to a server-tracked session ID.
func GenerateSessionToken(secret string, expiresHours int, userID uint64, employeeID *uint64, email, role, sessionID string) (string, error) {
	now := time.Now()
	claims := Claims{
		UserID:     userID,
		EmployeeID: employeeID,
		Email:      email,
		Role:       role,
		SessionID:  sessionID,
		RegisteredClaims: jwt.RegisteredClaims{
			Subject:   email,
			ID:        sessionID,
			IssuedAt:  jwt.NewNumericDate(now),
			ExpiresAt: jwt.NewNumericDate(now.Add(time.Duration(expiresHours) * time.Hour)),
		},
	}

	token := jwt.NewWithClaims(jwt.SigningMethodHS256, claims)
	return token.SignedString([]byte(secret))
}

// ParseToken validates a JWT string and extracts its claims.
func ParseToken(secret, tokenStr string) (*Claims, error) {
	token, err := jwt.ParseWithClaims(tokenStr, &Claims{}, func(t *jwt.Token) (interface{}, error) {
		if _, ok := t.Method.(*jwt.SigningMethodHMAC); !ok {
			return nil, errors.New("unexpected signing method")
		}
		return []byte(secret), nil
	})
	if err != nil {
		return nil, err
	}

	claims, ok := token.Claims.(*Claims)
	if !ok || !token.Valid {
		return nil, errors.New("invalid token")
	}
	return claims, nil
}

// AuthRequired enforces Bearer JWT authentication on protected routes and validates optional session state.
func AuthRequired(jwtSecret string, dbs ...*gorm.DB) gin.HandlerFunc {
	var db *gorm.DB
	if len(dbs) > 0 {
		db = dbs[0]
	}

	return func(c *gin.Context) {
		authHeader := c.GetHeader("Authorization")
		if authHeader == "" || !strings.HasPrefix(authHeader, "Bearer ") {
			c.AbortWithStatusJSON(http.StatusUnauthorized, gin.H{
				"success": false,
				"message": "missing or invalid authorization header",
			})
			return
		}

		tokenStr := strings.TrimSpace(strings.TrimPrefix(authHeader, "Bearer "))
		claims, err := ParseToken(jwtSecret, tokenStr)
		if err != nil {
			c.AbortWithStatusJSON(http.StatusUnauthorized, gin.H{
				"success": false,
				"message": "invalid or expired token",
			})
			return
		}

		if db != nil && claims.SessionID != "" {
			var sess model.UserSession
			if err := db.Where("token_id = ?", claims.SessionID).First(&sess).Error; err == nil {
				now := time.Now()
				if sess.RevokedAt != nil || now.After(sess.ExpiresAt) {
					c.AbortWithStatusJSON(http.StatusUnauthorized, gin.H{
						"success": false,
						"message": "session has been revoked or expired",
					})
					return
				}
				if now.Sub(sess.LastActiveAt) > time.Minute {
					_ = db.Model(&sess).Update("last_active_at", now).Error
				}
			}
		}

		c.Set(ContextUserIDKey, claims.UserID)
		c.Set(ContextEmailKey, claims.Email)
		c.Set(ContextRoleKey, claims.Role)
		if claims.SessionID != "" {
			c.Set(ContextSessionIDKey, claims.SessionID)
		}
		if claims.EmployeeID != nil {
			c.Set(ContextEmployeeIDKey, *claims.EmployeeID)
		}
		c.Next()
	}
}

// RequireRoles restricts route access to one of the specified roles.
func RequireRoles(allowedRoles ...string) gin.HandlerFunc {
	allowed := make(map[string]struct{}, len(allowedRoles))
	for _, role := range allowedRoles {
		allowed[role] = struct{}{}
	}

	return func(c *gin.Context) {
		roleVal, exists := c.Get(ContextRoleKey)
		role, ok := roleVal.(string)
		if !exists || !ok {
			c.AbortWithStatusJSON(http.StatusForbidden, gin.H{
				"success": false,
				"message": "role context missing",
			})
			return
		}

		if _, permitted := allowed[role]; !permitted {
			c.AbortWithStatusJSON(http.StatusForbidden, gin.H{
				"success": false,
				"message": "insufficient role permissions",
			})
			return
		}
		c.Next()
	}
}
