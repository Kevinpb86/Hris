package handler

import (
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
	"hris-backend/internal/middleware"
)

func OK(c *gin.Context, message string, data interface{}) {
	c.JSON(http.StatusOK, gin.H{
		"success": true,
		"message": message,
		"data":    data,
	})
}

func Created(c *gin.Context, message string, data interface{}) {
	c.JSON(http.StatusCreated, gin.H{
		"success": true,
		"message": message,
		"data":    data,
	})
}

func Fail(c *gin.Context, status int, message string) {
	c.JSON(status, gin.H{
		"success": false,
		"message": message,
	})
}

func GetUserID(c *gin.Context) (uint64, bool) {
	val, ok := c.Get(middleware.ContextUserIDKey)
	if !ok {
		return 0, false
	}
	id, ok := val.(uint64)
	return id, ok
}

func GetEmployeeID(c *gin.Context) (uint64, bool) {
	val, ok := c.Get(middleware.ContextEmployeeIDKey)
	if !ok {
		return 0, false
	}
	id, ok := val.(uint64)
	return id, ok
}

func GetRole(c *gin.Context) string {
	val, ok := c.Get(middleware.ContextRoleKey)
	if !ok {
		return ""
	}
	role, _ := val.(string)
	return role
}

func ParseUintParam(c *gin.Context, name string) (uint64, bool) {
	id, err := strconv.ParseUint(c.Param(name), 10, 64)
	if err != nil || id == 0 {
		Fail(c, http.StatusBadRequest, "invalid "+name)
		return 0, false
	}
	return id, true
}
