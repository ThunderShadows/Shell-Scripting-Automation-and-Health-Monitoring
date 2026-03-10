#!/bin/bash

################################################################################
# Bash Automated Health Check & Alert System
# Author: S G Sumanth
# Description: Monitors health of critical system services and triggers alerts
#              when anomalies are detected with optional self-healing mechanism
################################################################################

# Source utility modules
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/modules/logger.sh"

# Configuration
LOG_DIR="${SCRIPT_DIR}/logs"
CONFIG_FILE="${SCRIPT_DIR}/config/services.conf"
ALERT_LOG="${LOG_DIR}/health_alerts.log"
RECOVERY_LOG="${LOG_DIR}/recovery.log"

# Initialize logging
mkdir -p "$LOG_DIR"
init_logger "$LOG_DIR/health-monitor.log"

# Services to monitor (can be customized)
DEFAULT_SERVICES=("ssh" "cron")

# Thresholds
CPU_ALERT_THRESHOLD=90
MEMORY_ALERT_THRESHOLD=90
DISK_ALERT_THRESHOLD=95

# Self-healing option (set to true to enable auto-restart)
SELF_HEALING=${SELF_HEALING:-false}

################################################################################
# Function: show_help
# Description: Display help menu
################################################################################
show_help() {
    cat << EOF
Bash Automated Health Check & Alert System
Usage: $0 [OPTIONS]

OPTIONS:
    -h, --help              Display this help menu
    -s, --service <name>    Add a service to monitor
    -c, --check             Run health check once
    -m, --monitor           Run continuous monitoring (every 5 minutes)
    -a, --auto-heal         Enable self-healing (auto-restart failed services)
    -l, --list-alerts       Show recent alerts
    -r, --list-recovery     Show recovery log
    -v, --verbose           Enable verbose output

EXAMPLES:
    $0 --check                          # Run single health check
    $0 --monitor --auto-heal            # Continuous monitoring with auto-healing
    $0 --service nginx --service mysql  # Monitor specific services
    $0 --list-alerts                    # View recent alerts

MONITORED SERVICES (default):
    - ssh: SSH daemon
    - cron: Cron scheduler

Add more services using -s or by editing: $CONFIG_FILE

EOF
}

################################################################################
# Function: check_service
# Description: Check if a service is running
# Arguments: $1 - Service name
# Returns: 0 if running, 1 if stopped
################################################################################
check_service() {
    local service="$1"

    if systemctl is-active --quiet "$service" 2>/dev/null; then
        log_success "Service '$service' is running"
        return 0
    else
        log_error "Service '$service' is NOT running"
        return 1
    fi
}

################################################################################
# Function: check_process
# Description: Check if a process is running by name
# Arguments: $1 - Process name
# Returns: 0 if running, 1 if not running
################################################################################
check_process() {
    local process="$1"

    if pgrep -x "$process" > /dev/null 2>&1; then
        log_success "Process '$process' is running"
        return 0
    else
        log_error "Process '$process' is NOT running"
        return 1
    fi
}

################################################################################
# Function: restart_service
# Description: Attempt to restart a failed service
# Arguments: $1 - Service name
# Returns: 0 on success, 1 on failure
################################################################################
restart_service() {
    local service="$1"
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    log_warning "Attempting to restart service: $service"

    if sudo systemctl restart "$service" 2>/dev/null; then
        log_success "Service '$service' restarted successfully"
        echo "[$timestamp] Service '$service' restarted successfully" >> "$RECOVERY_LOG"
        return 0
    else
        log_error "Failed to restart service: $service"
        echo "[$timestamp] Failed to restart service '$service'" >> "$RECOVERY_LOG"
        return 1
    fi
}

################################################################################
# Function: send_alert
# Description: Log alert to alert log file
# Arguments: $1 - Alert message
################################################################################
send_alert() {
    local message="$1"
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    echo "[$timestamp] ALERT: $message" >> "$ALERT_LOG"
    log_warning "ALERT: $message"

    # In a production environment, you could send email/SMS/Slack notifications here
    # Example: echo "$message" | mail -s "System Alert" admin@example.com
}

################################################################################
# Function: check_cpu_usage
# Description: Check CPU usage and alert if threshold exceeded
################################################################################
check_cpu_usage() {
    local cpu_usage
    cpu_usage=$(top -bn1 | grep "Cpu(s)" | sed "s/.*, *\([0-9.]*\)%* id.*/\1/" | awk '{print 100 - $1}')
    local cpu_int
    cpu_int=$(printf "%.0f" "$cpu_usage")

    if [ "$cpu_int" -gt "$CPU_ALERT_THRESHOLD" ]; then
        send_alert "High CPU usage detected: ${cpu_usage}%"
        return 1
    else
        log_info "CPU usage is normal: ${cpu_usage}%"
        return 0
    fi
}

################################################################################
# Function: check_memory_usage
# Description: Check memory usage and alert if threshold exceeded
################################################################################
check_memory_usage() {
    local mem_usage
    mem_usage=$(free | grep Mem | awk '{printf("%.0f", ($3/$2) * 100.0)}')

    if [ "$mem_usage" -gt "$MEMORY_ALERT_THRESHOLD" ]; then
        send_alert "High memory usage detected: ${mem_usage}%"
        return 1
    else
        log_info "Memory usage is normal: ${mem_usage}%"
        return 0
    fi
}

################################################################################
# Function: check_disk_usage
# Description: Check disk usage and alert if threshold exceeded
################################################################################
check_disk_usage() {
    local disk_usage
    disk_usage=$(df -h / | awk 'NR==2 {print $5}' | sed 's/%//')

    if [ "$disk_usage" -gt "$DISK_ALERT_THRESHOLD" ]; then
        send_alert "Low disk space detected: ${disk_usage}% used"
        return 1
    else
        log_info "Disk usage is normal: ${disk_usage}%"
        return 0
    fi
}

################################################################################
# Function: monitor_services
# Description: Monitor all configured services
# Arguments: $@ - List of services to monitor
################################################################################
monitor_services() {
    local services=("$@")
    local failed_services=()

    log_info "Starting service health check"
    echo ""
    echo "=============================================================================="
    echo "                    SERVICE HEALTH CHECK"
    echo "=============================================================================="
    echo "Time: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "------------------------------------------------------------------------------"
    echo ""

    # Check each service
    for service in "${services[@]}"; do
        if ! check_service "$service"; then
            failed_services+=("$service")
            send_alert "Service '$service' is down"

            # Self-healing: attempt to restart
            if [ "$SELF_HEALING" = true ]; then
                log_info "Self-healing enabled, attempting to restart $service"
                restart_service "$service"

                # Verify restart was successful
                sleep 2
                if check_service "$service"; then
                    log_success "Self-healing successful for $service"
                else
                    log_error "Self-healing failed for $service - manual intervention required"
                    send_alert "Self-healing failed for $service - manual intervention required"
                fi
            fi
        fi
    done

    echo ""
    echo "------------------------------------------------------------------------------"

    # Check system resources
    log_info "Checking system resources"
    check_cpu_usage
    check_memory_usage
    check_disk_usage

    echo ""
    echo "=============================================================================="

    # Summary
    if [ ${#failed_services[@]} -gt 0 ]; then
        echo "FAILED SERVICES: ${failed_services[*]}"
        log_error "Health check completed with ${#failed_services[@]} service(s) down"
    else
        echo "ALL SERVICES OPERATIONAL"
        log_success "Health check completed - all services running"
    fi
    echo "=============================================================================="
    echo ""
}

################################################################################
# Function: continuous_monitoring
# Description: Run continuous monitoring loop
# Arguments: $@ - List of services to monitor
################################################################################
continuous_monitoring() {
    local services=("$@")
    local interval=300  # 5 minutes

    log_info "Starting continuous monitoring (interval: ${interval}s)"
    echo "Monitoring services: ${services[*]}"
    echo "Press Ctrl+C to stop..."
    echo ""

    while true; do
        monitor_services "${services[@]}"
        log_info "Next check in ${interval} seconds..."
        sleep "$interval"
    done
}

################################################################################
# Function: list_alerts
# Description: Display recent alerts from alert log
################################################################################
list_alerts() {
    if [ ! -f "$ALERT_LOG" ]; then
        echo "No alerts found."
        return
    fi

    echo ""
    echo "=============================================================================="
    echo "                    RECENT ALERTS"
    echo "=============================================================================="
    echo ""
    tail -20 "$ALERT_LOG"
    echo ""
    echo "=============================================================================="
    echo "Showing last 20 alerts. Full log: $ALERT_LOG"
    echo "=============================================================================="
    echo ""
}

################################################################################
# Function: list_recovery
# Description: Display recovery log
################################################################################
list_recovery() {
    if [ ! -f "$RECOVERY_LOG" ]; then
        echo "No recovery attempts logged."
        return
    fi

    echo ""
    echo "=============================================================================="
    echo "                    RECOVERY LOG"
    echo "=============================================================================="
    echo ""
    cat "$RECOVERY_LOG"
    echo ""
    echo "=============================================================================="
    echo ""
}

################################################################################
# Function: main
# Description: Main function to parse arguments and execute
################################################################################
main() {
    local services=()
    local run_mode="check"  # check, monitor

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -s|--service)
                if [ -z "$2" ]; then
                    log_error "Service name not specified"
                    exit 1
                fi
                services+=("$2")
                shift 2
                ;;
            -c|--check)
                run_mode="check"
                shift
                ;;
            -m|--monitor)
                run_mode="monitor"
                shift
                ;;
            -a|--auto-heal)
                SELF_HEALING=true
                log_info "Self-healing enabled"
                shift
                ;;
            -l|--list-alerts)
                list_alerts
                exit 0
                ;;
            -r|--list-recovery)
                list_recovery
                exit 0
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

    # Use default services if none specified
    if [ ${#services[@]} -eq 0 ]; then
        services=("${DEFAULT_SERVICES[@]}")
        log_info "Using default services: ${services[*]}"
    fi

    # Execute based on run mode
    case $run_mode in
        check)
            monitor_services "${services[@]}"
            ;;
        monitor)
            continuous_monitoring "${services[@]}"
            ;;
    esac

    exit 0
}

# Execute main function
main "$@"
