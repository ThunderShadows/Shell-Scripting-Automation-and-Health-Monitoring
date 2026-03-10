#!/bin/bash

################################################################################
# System Health Module
# Description: Gathers CPU, memory, disk metrics and monitors system services
################################################################################

# Thresholds for alerts
CPU_THRESHOLD=80
MEMORY_THRESHOLD=85
DISK_THRESHOLD=90

################################################################################
# Function: get_cpu_usage
# Description: Get current CPU usage percentage
# Returns: CPU usage percentage
################################################################################
get_cpu_usage() {
    local cpu_usage
    # Get CPU idle percentage and calculate usage
    cpu_usage=$(top -bn1 | grep "Cpu(s)" | sed "s/.*, *\([0-9.]*\)%* id.*/\1/" | awk '{print 100 - $1}')
    echo "$cpu_usage"
}

################################################################################
# Function: get_memory_usage
# Description: Get current memory usage percentage
# Returns: Memory usage percentage
################################################################################
get_memory_usage() {
    local memory_usage
    memory_usage=$(free | grep Mem | awk '{printf("%.2f", ($3/$2) * 100.0)}')
    echo "$memory_usage"
}

################################################################################
# Function: get_disk_usage
# Description: Get disk usage for root filesystem
# Returns: Disk usage percentage
################################################################################
get_disk_usage() {
    local disk_usage
    disk_usage=$(df -h / | awk 'NR==2 {print $5}' | sed 's/%//')
    echo "$disk_usage"
}

################################################################################
# Function: get_system_uptime
# Description: Get system uptime
# Returns: System uptime string
################################################################################
get_system_uptime() {
    uptime -p 2>/dev/null || uptime | awk -F'( |,|:)+' '{print $6,$7",",$8,"hours,",$9,"minutes"}'
}

################################################################################
# Function: get_load_average
# Description: Get system load average
# Returns: Load average (1, 5, 15 minutes)
################################################################################
get_load_average() {
    uptime | awk -F'load average:' '{print $2}'
}

################################################################################
# Function: check_service_status
# Description: Check if a systemd service is running
# Arguments: $1 - Service name
# Returns: 0 if running, 1 if not running
################################################################################
check_service_status() {
    local service_name="$1"

    if systemctl is-active --quiet "$service_name" 2>/dev/null; then
        return 0
    else
        return 1
    fi
}

################################################################################
# Function: get_process_count
# Description: Get total number of running processes
# Returns: Process count
################################################################################
get_process_count() {
    ps aux | wc -l
}

################################################################################
# Function: get_top_cpu_processes
# Description: Get top 5 CPU-consuming processes
################################################################################
get_top_cpu_processes() {
    echo "Top 5 CPU-consuming processes:"
    ps aux --sort=-%cpu | head -6 | tail -5 | awk '{printf "%-10s %-8s %-6s %s\n", $1, $2, $3"%", $11}'
}

################################################################################
# Function: get_top_memory_processes
# Description: Get top 5 memory-consuming processes
################################################################################
get_top_memory_processes() {
    echo "Top 5 memory-consuming processes:"
    ps aux --sort=-%mem | head -6 | tail -5 | awk '{printf "%-10s %-8s %-6s %s\n", $1, $2, $4"%", $11}'
}

################################################################################
# Function: generate_health_report
# Description: Generate comprehensive system health report
# Arguments: $1 - Report output directory
################################################################################
generate_health_report() {
    local report_dir="$1"
    local timestamp
    timestamp=$(date '+%Y%m%d_%H%M%S')
    local report_file="${report_dir}/health_report_${timestamp}.txt"

    log_info "Generating system health report: $report_file"

    {
        echo "=============================================================================="
        echo "                    SYSTEM HEALTH REPORT"
        echo "=============================================================================="
        echo "Generated: $(date '+%Y-%m-%d %H:%M:%S')"
        echo "Hostname: $(hostname)"
        echo "Kernel: $(uname -r)"
        echo "=============================================================================="
        echo ""

        echo "SYSTEM UPTIME:"
        echo "  $(get_system_uptime)"
        echo ""

        echo "LOAD AVERAGE:"
        echo "  $(get_load_average)"
        echo ""

        echo "CPU USAGE:"
        local cpu_usage
        cpu_usage=$(get_cpu_usage)
        echo "  Current: ${cpu_usage}%"
        if (( $(echo "$cpu_usage > $CPU_THRESHOLD" | bc -l 2>/dev/null || echo 0) )); then
            echo "  Status: WARNING - High CPU usage!"
        else
            echo "  Status: OK"
        fi
        echo ""

        echo "MEMORY USAGE:"
        local mem_usage
        mem_usage=$(get_memory_usage)
        local mem_info
        mem_info=$(free -h | grep Mem)
        echo "  Current: ${mem_usage}%"
        echo "  Details: $mem_info"
        if (( $(echo "$mem_usage > $MEMORY_THRESHOLD" | bc -l 2>/dev/null || echo 0) )); then
            echo "  Status: WARNING - High memory usage!"
        else
            echo "  Status: OK"
        fi
        echo ""

        echo "DISK USAGE:"
        local disk_usage
        disk_usage=$(get_disk_usage)
        echo "  Root filesystem: ${disk_usage}%"
        df -h | grep -E '^/dev/'
        if [ "$disk_usage" -gt "$DISK_THRESHOLD" ]; then
            echo "  Status: WARNING - Low disk space!"
        else
            echo "  Status: OK"
        fi
        echo ""

        echo "RUNNING PROCESSES:"
        echo "  Total: $(get_process_count)"
        echo ""

        echo "------------------------------------------------------------------------------"
        get_top_cpu_processes
        echo ""

        echo "------------------------------------------------------------------------------"
        get_top_memory_processes
        echo ""

        echo "------------------------------------------------------------------------------"
        echo "NETWORK INTERFACES:"
        ip -br addr 2>/dev/null || ifconfig 2>/dev/null | grep -E '^[a-z]' || echo "Network info unavailable"
        echo ""

        echo "=============================================================================="
        echo "                    END OF REPORT"
        echo "=============================================================================="
    } > "$report_file"

    log_success "Health report generated: $report_file"

    # Display report to console if verbose
    if [ "$VERBOSE" = true ]; then
        cat "$report_file"
    fi
}

################################################################################
# Function: comprehensive_health_check
# Description: Perform comprehensive health check with alerts
################################################################################
comprehensive_health_check() {
    echo ""
    echo "=============================================================================="
    echo "                COMPREHENSIVE SYSTEM HEALTH CHECK"
    echo "=============================================================================="
    echo ""

    local alerts=()

    # Check CPU
    local cpu_usage
    cpu_usage=$(get_cpu_usage)
    echo "CPU Usage: ${cpu_usage}%"
    if (( $(echo "$cpu_usage > $CPU_THRESHOLD" | bc -l 2>/dev/null || echo 0) )); then
        alerts+=("CPU usage is high: ${cpu_usage}%")
        log_warning "CPU usage is high: ${cpu_usage}%"
    else
        log_success "CPU usage is normal: ${cpu_usage}%"
    fi

    # Check Memory
    local mem_usage
    mem_usage=$(get_memory_usage)
    echo "Memory Usage: ${mem_usage}%"
    if (( $(echo "$mem_usage > $MEMORY_THRESHOLD" | bc -l 2>/dev/null || echo 0) )); then
        alerts+=("Memory usage is high: ${mem_usage}%")
        log_warning "Memory usage is high: ${mem_usage}%"
    else
        log_success "Memory usage is normal: ${mem_usage}%"
    fi

    # Check Disk
    local disk_usage
    disk_usage=$(get_disk_usage)
    echo "Disk Usage: ${disk_usage}%"
    if [ "$disk_usage" -gt "$DISK_THRESHOLD" ]; then
        alerts+=("Disk usage is high: ${disk_usage}%")
        log_warning "Disk usage is high: ${disk_usage}%"
    else
        log_success "Disk usage is normal: ${disk_usage}%"
    fi

    echo ""
    echo "System Uptime: $(get_system_uptime)"
    echo "Load Average: $(get_load_average)"
    echo ""

    # Summary
    echo "=============================================================================="
    if [ ${#alerts[@]} -gt 0 ]; then
        echo "ALERTS DETECTED: ${#alerts[@]}"
        echo "------------------------------------------------------------------------------"
        for alert in "${alerts[@]}"; do
            echo "  - $alert"
        done
    else
        echo "ALL SYSTEMS OPERATIONAL"
    fi
    echo "=============================================================================="
    echo ""
}
