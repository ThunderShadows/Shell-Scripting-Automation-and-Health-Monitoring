#!/bin/bash

################################################################################
# Shell Scripting Automation Toolkit
# Author: S G Sumanth
# Description: Modular Bash Script toolkit to automate core tasks in Linux/Unix
#              environment, streamlining DevOps workflows and enhancing efficiency
################################################################################

# Source utility modules
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/modules/logger.sh"
source "${SCRIPT_DIR}/modules/file_manager.sh"
source "${SCRIPT_DIR}/modules/system_health.sh"

# Configuration
CONFIG_FILE="${SCRIPT_DIR}/config/config.conf"
LOG_DIR="${SCRIPT_DIR}/logs"
BACKUP_DIR="${SCRIPT_DIR}/backups"

# Ensure required directories exist
mkdir -p "$LOG_DIR" "$BACKUP_DIR"

# Initialize logging
init_logger "$LOG_DIR/automation-toolkit.log"

################################################################################
# Function: show_help
# Description: Display help menu with all available options
################################################################################
show_help() {
    cat << EOF
Shell Scripting Automation Toolkit
Usage: $0 [OPTIONS]

OPTIONS:
    -h, --help              Display this help menu
    -b, --backup <path>     Backup specified directory or file
    -c, --cleanup <path>    Clean up old files in specified directory
    -z, --compress <path>   Compress specified directory or file
    -s, --health            Generate system health report
    -a, --all-health        Comprehensive system health check with alerts
    -r, --restore <backup>  Restore from backup file
    -l, --list-backups      List all available backups
    -d, --disk-usage <path> Show disk usage for specified path
    -v, --verbose           Enable verbose output

EXAMPLES:
    $0 --backup /home/user/documents
    $0 --cleanup /tmp --verbose
    $0 --compress /var/log
    $0 --health
    $0 --all-health

NOTES:
    - All operations are logged to: $LOG_DIR/automation-toolkit.log
    - Backups are stored in: $BACKUP_DIR
    - System health reports are saved in: $LOG_DIR

EOF
}

################################################################################
# Function: check_dependencies
# Description: Check for required system dependencies
################################################################################
check_dependencies() {
    local deps=("tar" "gzip" "df" "du" "systemctl")
    local missing=()

    for dep in "${deps[@]}"; do
        if ! command -v "$dep" &> /dev/null; then
            missing+=("$dep")
        fi
    done

    if [ ${#missing[@]} -gt 0 ]; then
        log_error "Missing required dependencies: ${missing[*]}"
        echo "Please install the following packages: ${missing[*]}"
        exit 1
    fi
}

################################################################################
# Function: main
# Description: Main function to parse arguments and execute commands
################################################################################
main() {
    # Check dependencies first
    check_dependencies

    # Parse command line arguments
    if [ $# -eq 0 ]; then
        show_help
        exit 0
    fi

    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -b|--backup)
                if [ -z "$2" ]; then
                    log_error "Backup path not specified"
                    exit 1
                fi
                log_info "Starting backup of: $2"
                create_backup "$2" "$BACKUP_DIR"
                shift 2
                ;;
            -c|--cleanup)
                if [ -z "$2" ]; then
                    log_error "Cleanup path not specified"
                    exit 1
                fi
                log_info "Starting cleanup of: $2"
                cleanup_old_files "$2" 30
                shift 2
                ;;
            -z|--compress)
                if [ -z "$2" ]; then
                    log_error "Compress path not specified"
                    exit 1
                fi
                log_info "Starting compression of: $2"
                compress_directory "$2"
                shift 2
                ;;
            -s|--health)
                log_info "Generating system health report"
                generate_health_report "$LOG_DIR"
                shift
                ;;
            -a|--all-health)
                log_info "Running comprehensive health check"
                comprehensive_health_check
                shift
                ;;
            -r|--restore)
                if [ -z "$2" ]; then
                    log_error "Backup file not specified"
                    exit 1
                fi
                log_info "Restoring from backup: $2"
                restore_backup "$2"
                shift 2
                ;;
            -l|--list-backups)
                log_info "Listing available backups"
                list_backups "$BACKUP_DIR"
                shift
                ;;
            -d|--disk-usage)
                if [ -z "$2" ]; then
                    log_error "Path not specified for disk usage"
                    exit 1
                fi
                log_info "Checking disk usage for: $2"
                check_disk_usage "$2"
                shift 2
                ;;
            -v|--verbose)
                VERBOSE=true
                log_info "Verbose mode enabled"
                shift
                ;;
            *)
                log_error "Unknown option: $1"
                echo "Use --help for usage information"
                exit 1
                ;;
        esac
    done

    log_info "Automation toolkit execution completed successfully"
    exit 0
}

# Execute main function
main "$@"
