package util

import (
	"fmt"
)

// ErrorType represents different categories of errors
type ErrorType string

const (
	ErrorTypeConfig       ErrorType = "CONFIG"
	ErrorTypeAuth         ErrorType = "AUTH"
	ErrorTypeNetwork      ErrorType = "NETWORK"
	ErrorTypePermission   ErrorType = "PERMISSION"
	ErrorTypeValidation   ErrorType = "VALIDATION"
	ErrorTypeNotFound     ErrorType = "NOT_FOUND"
	ErrorTypeInvalidToken ErrorType = "INVALID_TOKEN"
	ErrorTypeAWS          ErrorType = "AWS"
	ErrorTypeDatabricks   ErrorType = "DATABRICKS"
)

// AppError represents a custom application error with context
type AppError struct {
	Type       ErrorType
	Message    string
	Suggestion string
	Underlying error
}

// Error implements the error interface
func (e *AppError) Error() string {
	if e.Underlying != nil {
		return fmt.Sprintf("[%s] %s: %v", e.Type, e.Message, e.Underlying)
	}
	return fmt.Sprintf("[%s] %s", e.Type, e.Message)
}

// Unwrap returns the underlying error
func (e *AppError) Unwrap() error {
	return e.Underlying
}

// NewError creates a new AppError
func NewError(errType ErrorType, message string, underlying error) *AppError {
	return &AppError{
		Type:       errType,
		Message:    message,
		Underlying: underlying,
	}
}

// WithSuggestion adds a suggestion to an error
func (e *AppError) WithSuggestion(suggestion string) *AppError {
	e.Suggestion = suggestion
	return e
}

// PrintError prints an AppError with formatting
func (e *AppError) PrintError() {
	PrintError("%s", e.Message)

	if e.Underlying != nil {
		PrintIndented("Error details: %v", e.Underlying)
	}

	if e.Suggestion != "" {
		PrintWarning("Suggestion: %s", e.Suggestion)
	}
}

// Common error constructors for convenience

// ConfigError creates a configuration error
func ConfigError(message string, err error) *AppError {
	return NewError(ErrorTypeConfig, message, err).
		WithSuggestion("Check your ~/.databrickscfg or ~/.aws/config files")
}

// AuthError creates an authentication error
func AuthError(message string, err error) *AppError {
	return NewError(ErrorTypeAuth, message, err).
		WithSuggestion("Try running 'databricks auth login' or 'aws sso login'")
}

// NetworkError creates a network error
func NetworkError(message string, err error) *AppError {
	return NewError(ErrorTypeNetwork, message, err).
		WithSuggestion("Check your internet connection and try again")
}

// PermissionError creates a permission error
func PermissionError(message string, err error) *AppError {
	return NewError(ErrorTypePermission, message, err).
		WithSuggestion("Verify you have the required permissions")
}

// ValidationError creates a validation error
func ValidationError(message string, err error) *AppError {
	return NewError(ErrorTypeValidation, message, err)
}

// NotFoundError creates a not found error
func NotFoundError(resource, name string) *AppError {
	return NewError(ErrorTypeNotFound,
		fmt.Sprintf("%s '%s' not found", resource, name),
		nil)
}

// InvalidTokenError creates an invalid token error
func InvalidTokenError(message string) *AppError {
	return NewError(ErrorTypeInvalidToken, message, nil).
		WithSuggestion("Generate a new token using 'dataops-cli token update'")
}

// AWSError creates an AWS-related error
func AWSError(message string, err error) *AppError {
	return NewError(ErrorTypeAWS, message, err)
}

// DatabricksError creates a Databricks-related error
func DatabricksError(message string, err error) *AppError {
	return NewError(ErrorTypeDatabricks, message, err)
}

// NewValidationError creates a validation error for missing required fields
func NewValidationError(field, message string) *AppError {
	return NewError(ErrorTypeValidation,
		fmt.Sprintf("Validation failed for '%s': %s", field, message),
		nil)
}

// NewAuthError creates an authentication error for a specific profile
func NewAuthError(profile, message string) *AppError {
	return NewError(ErrorTypeAuth,
		fmt.Sprintf("Authentication failed for profile '%s': %s", profile, message),
		nil).WithSuggestion("Try running 'databricks auth login --profile " + profile + "'")
}
