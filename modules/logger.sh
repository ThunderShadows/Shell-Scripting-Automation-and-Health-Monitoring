#!/bin/bash

################################################################################
# Logger Module
# Description: Provides user-friendly logging with timestamps and log levels
################################################################################

# Color codes for terminal output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Log file path (set by init_logger)
LOG_FILE=""
VERBOSE=${VERBOSE:-false}

################################################################################
# Function: init_logger
# Description: Initialize the logger with a log file path
# Arguments: $1 - Log file path
################################################################################
init_logger() {
    LOG_FILE="$1"

    # Create log directory if it doesn't exist
    local log_dir
    log_dir=$(dirname "$LOG_FILE")
    mkdir -p "$log_dir"

    # Initialize log file with header
    echo "==============================================================================" >> "$LOG_FILE"
    echo "Log started at: $(date '+%Y-%m-%d %H:%M:%S')" >> "$LOG_FILE"
    echo "==============================================================================" >> "$LOG_FILE"
}

################################################################################
# Function: log_message
# Description: General logging function with timestamp
# Arguments: $1 - Log level, $2 - Message, $3 - Color code
################################################################################
log_message() {
    local level="$1"
    local message="$2"
    local color="${3:-$NC}"
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    # Write to log file
    if [ -n "$LOG_FILE" ]; then
        echo "[$timestamp] [$level] $message" >> "$LOG_FILE"
    fi

    # Write to console
    if [ "$VERBOSE" = true ] || [ "$level" = "ERROR" ] || [ "$level" = "SUCCESS" ]; then
        echo -e "${color}[$timestamp] [$level] $message${NC}"
    fi
}

################################################################################
# Function: log_info
# Description: Log informational message
# Arguments: $1 - Message
################################################################################
log_info() {
    log_message "INFO" "$1" "$BLUE"
}

################################################################################
# Function: log_success
# Description: Log success message
# Arguments: $1 - Message
################################################################################
log_success() {
    log_message "SUCCESS" "$1" "$GREEN"
}

################################################################################
# Function: log_warning
# Description: Log warning message
# Arguments: $1 - Message
################################################################################
log_warning() {
    log_message "WARNING" "$1" "$YELLOW"
}

################################################################################
# Function: log_error
# Description: Log error message
# Arguments: $1 - Message
################################################################################
log_error() {
    log_message "ERROR" "$1" "$RED"
}

################################################################################
# Function: log_command
# Description: Log a command execution
# Arguments: $1 - Command
################################################################################
log_command() {
    log_info "Executing: $1"
}

################################################################################
# Function: check_exit_code
# Description: Check command exit code and log accordingly
# Arguments: $1 - Exit code, $2 - Success message, $3 - Error message
# Returns: Exit code passed as argument
################################################################################
check_exit_code() {
    local exit_code=$1
    local success_msg="$2"
    local error_msg="$3"

    if [ $exit_code -eq 0 ]; then
        log_success "$success_msg"
    else
        log_error "$error_msg (Exit code: $exit_code)"
    fi

    return $exit_code
}
