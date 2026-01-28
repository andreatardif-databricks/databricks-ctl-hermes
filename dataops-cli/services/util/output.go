package util

import (
	"encoding/json"
	"fmt"
	"strings"
	"time"

	"github.com/fatih/color"
)

// Color definitions for consistent output
var (
	SuccessColor = color.New(color.FgGreen, color.Bold)
	ErrorColor   = color.New(color.FgRed, color.Bold)
	WarningColor = color.New(color.FgYellow, color.Bold)
	InfoColor    = color.New(color.FgCyan)
	DebugColor   = color.New(color.FgWhite, color.Faint)
)

// Emoji constants for visual feedback
const (
	EmojiSuccess   = "✅"
	EmojiError     = "❌"
	EmojiWarning   = "⚠️"
	EmojiInfo      = "ℹ️"
	EmojiSearch    = "🔍"
	EmojiKey       = "🔑"
	EmojiWrite     = "📝"
	EmojiTest      = "🧪"
	EmojiCelebrate = "🎉"
	EmojiRocket    = "🚀"
	EmojiLock      = "🔒"
	EmojiCloud     = "☁️"
)

// PrintSuccess prints a success message with emoji
func PrintSuccess(message string, args ...interface{}) {
	msg := fmt.Sprintf(message, args...)
	SuccessColor.Printf("%s %s\n", EmojiSuccess, msg)
}

// PrintError prints an error message with emoji
func PrintError(message string, args ...interface{}) {
	msg := fmt.Sprintf(message, args...)
	ErrorColor.Printf("%s %s\n", EmojiError, msg)
}

// PrintWarning prints a warning message with emoji
func PrintWarning(message string, args ...interface{}) {
	msg := fmt.Sprintf(message, args...)
	WarningColor.Printf("%s %s\n", EmojiWarning, msg)
}

// PrintInfo prints an info message with emoji
func PrintInfo(emoji, message string, args ...interface{}) {
	msg := fmt.Sprintf(message, args...)
	InfoColor.Printf("%s %s\n", emoji, msg)
}

// PrintDebug prints a debug message (only if debug mode is enabled)
func PrintDebug(message string, args ...interface{}) {
	msg := fmt.Sprintf(message, args...)
	DebugColor.Printf("DEBUG: %s\n", msg)
}

// PrintPlain prints a plain message without color or emoji
func PrintPlain(message string, args ...interface{}) {
	fmt.Printf(message+"\n", args...)
}

// PrintIndented prints an indented message (for nested information)
func PrintIndented(message string, args ...interface{}) {
	msg := fmt.Sprintf(message, args...)
	fmt.Printf("   %s\n", msg)
}

// PrintStep prints a step in a process
func PrintStep(emoji, message string, args ...interface{}) {
	msg := fmt.Sprintf(message, args...)
	fmt.Printf("%s %s\n", emoji, msg)
}

// Spinner represents a simple text-based progress indicator
type Spinner struct {
	message string
	active  bool
}

// NewSpinner creates a new spinner with a message
func NewSpinner(message string) *Spinner {
	return &Spinner{
		message: message,
		active:  false,
	}
}

// Start starts the spinner (simplified for now)
func (s *Spinner) Start() {
	s.active = true
	fmt.Printf("%s %s...\n", EmojiSearch, s.message)
}

// Stop stops the spinner and shows a completion message
func (s *Spinner) Stop(success bool, message string) {
	s.active = false
	if success {
		PrintSuccess(message)
	} else {
		PrintError(message)
	}
}

// Update updates the spinner message
func (s *Spinner) Update(message string) {
	if s.active {
		fmt.Printf("   %s\n", message)
	}
}

// Global flags
var (
	verbose      bool
	debug        bool
	outputFormat string = "text"
)

// SetVerbose sets the verbose mode for debug output
func SetVerbose(v bool) {
	verbose = v
}

// IsVerbose returns whether verbose mode is enabled
func IsVerbose() bool {
	return verbose
}

// SetDebug sets the debug mode
func SetDebug(d bool) {
	debug = d
	if d {
		verbose = true // Debug implies verbose
	}
}

// IsDebug returns whether debug mode is enabled
func IsDebug() bool {
	return debug
}

// SetOutputFormat sets the output format (text or json)
func SetOutputFormat(format string) {
	if format == "json" || format == "text" {
		outputFormat = format
	}
}

// GetOutputFormat returns the current output format
func GetOutputFormat() string {
	return outputFormat
}

// Header prints a prominent header
func Header(title string) {
	fmt.Println()
	fmt.Printf("═══════════════════════════════════════════════\n")
	fmt.Printf("  %s\n", title)
	fmt.Printf("═══════════════════════════════════════════════\n")
	fmt.Println()
}

// Step prints a numbered step in a process
func Step(number int, description string) {
	fmt.Printf("\n%s Step %d: %s\n", EmojiRocket, number, description)
}

// Debug prints debug information (only if verbose mode is enabled)
func Debug(format string, args ...interface{}) {
	if verbose || debug {
		PrintDebug(format, args...)
	}
}

// Info prints an informational message
func Info(format string, args ...interface{}) {
	fmt.Printf(format+"\n", args...)
}

// Success prints a success message (wrapper for PrintSuccess)
func Success(format string, args ...interface{}) {
	PrintSuccess(format, args...)
}

// Error prints an error message (wrapper for PrintError)
func Error(format string, args ...interface{}) {
	PrintError(format, args...)
}

// KeyValue prints a key-value pair
func KeyValue(key, value string) {
	InfoColor.Printf("  %-20s : %s\n", key, value)
}

// Separator prints a visual separator
func Separator() {
	fmt.Println("───────────────────────────────────────────────")
}

// GetCurrentTimestamp returns the current timestamp in ISO 8601 format
func GetCurrentTimestamp() string {
	return time.Now().UTC().Format(time.RFC3339)
}

// SectionHeader prints a section header for reports
func SectionHeader(title string) {
	fmt.Println()
	InfoColor.Printf("▶ %s\n", strings.ToUpper(title))
	Separator()
}

// FormatJSON formats any data structure as pretty-printed JSON
func FormatJSON(data interface{}) (string, error) {
	jsonBytes, err := json.MarshalIndent(data, "", "  ")
	if err != nil {
		return "", err
	}
	return string(jsonBytes), nil
}

// PrintJSON prints data as JSON to stdout
func PrintJSON(data interface{}) error {
	jsonStr, err := FormatJSON(data)
	if err != nil {
		return err
	}
	fmt.Println(jsonStr)
	return nil
}

// Verbose prints a message only if verbose mode is enabled
func Verbose(format string, args ...interface{}) {
	if verbose {
		Info(format, args...)
	}
}

// CLIError wraps an error with a user-friendly message for CLI output
func CLIError(message string, err error) error {
	if err != nil {
		return fmt.Errorf("%s: %w", message, err)
	}
	return fmt.Errorf("%s", message)
}
