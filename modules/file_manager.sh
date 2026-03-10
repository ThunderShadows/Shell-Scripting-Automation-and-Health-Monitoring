#!/bin/bash

################################################################################
# File Management Module
# Description: Automated backup, cleanup, and compression utilities
################################################################################

################################################################################
# Function: create_backup
# Description: Create a compressed backup of a directory or file
# Arguments: $1 - Source path, $2 - Backup destination directory
# Returns: 0 on success, 1 on failure
################################################################################
create_backup() {
    local source_path="$1"
    local backup_dir="$2"
    local timestamp
    timestamp=$(date '+%Y%m%d_%H%M%S')
    local source_name
    source_name=$(basename "$source_path")
    local backup_file="${backup_dir}/${source_name}_${timestamp}.tar.gz"

    # Validate source path
    if [ ! -e "$source_path" ]; then
        log_error "Source path does not exist: $source_path"
        return 1
    fi

    # Create backup directory if it doesn't exist
    mkdir -p "$backup_dir"

    # Create backup
    log_info "Creating backup of $source_path"
    log_info "Backup destination: $backup_file"

    if tar -czf "$backup_file" -C "$(dirname "$source_path")" "$(basename "$source_path")" 2>/dev/null; then
        local backup_size
        backup_size=$(du -h "$backup_file" | cut -f1)
        log_success "Backup created successfully: $backup_file (Size: $backup_size)"
        return 0
    else
        log_error "Failed to create backup of $source_path"
        return 1
    fi
}

################################################################################
# Function: restore_backup
# Description: Restore from a backup file
# Arguments: $1 - Backup file path, $2 - Restore destination (optional)
# Returns: 0 on success, 1 on failure
################################################################################
restore_backup() {
    local backup_file="$1"
    local restore_dest="${2:-.}"

    # Validate backup file
    if [ ! -f "$backup_file" ]; then
        log_error "Backup file does not exist: $backup_file"
        return 1
    fi

    # Create restore directory if it doesn't exist
    mkdir -p "$restore_dest"

    log_info "Restoring from backup: $backup_file"
    log_info "Restore destination: $restore_dest"

    if tar -xzf "$backup_file" -C "$restore_dest" 2>/dev/null; then
        log_success "Backup restored successfully to $restore_dest"
        return 0
    else
        log_error "Failed to restore backup from $backup_file"
        return 1
    fi
}

################################################################################
# Function: list_backups
# Description: List all available backups in the backup directory
# Arguments: $1 - Backup directory
################################################################################
list_backups() {
    local backup_dir="$1"

    if [ ! -d "$backup_dir" ]; then
        log_warning "Backup directory does not exist: $backup_dir"
        return 1
    fi

    echo ""
    echo "=============================================================================="
    echo "Available Backups in: $backup_dir"
    echo "=============================================================================="
    echo ""

    local count=0
    while IFS= read -r backup_file; do
        if [ -f "$backup_file" ]; then
            local filename
            filename=$(basename "$backup_file")
            local size
            size=$(du -h "$backup_file" | cut -f1)
            local date
            date=$(stat -c '%y' "$backup_file" 2>/dev/null || stat -f '%Sm' "$backup_file" 2>/dev/null)

            echo "File: $filename"
            echo "Size: $size"
            echo "Date: $date"
            echo "Path: $backup_file"
            echo "------------------------------------------------------------------------------"
            ((count++))
        fi
    done < <(find "$backup_dir" -name "*.tar.gz" -type f 2>/dev/null | sort -r)

    if [ $count -eq 0 ]; then
        echo "No backups found."
    else
        echo "Total backups: $count"
    fi
    echo ""
}

################################################################################
# Function: cleanup_old_files
# Description: Remove files older than specified days
# Arguments: $1 - Directory path, $2 - Age in days (default: 30)
# Returns: 0 on success, 1 on failure
################################################################################
cleanup_old_files() {
    local dir_path="$1"
    local days="${2:-30}"

    # Validate directory
    if [ ! -d "$dir_path" ]; then
        log_error "Directory does not exist: $dir_path"
        return 1
    fi

    log_info "Cleaning up files older than $days days in: $dir_path"

    # Find and remove old files
    local file_count=0
    while IFS= read -r file; do
        if [ -f "$file" ]; then
            log_info "Removing old file: $file"
            rm -f "$file"
            ((file_count++))
        fi
    done < <(find "$dir_path" -type f -mtime +$days 2>/dev/null)

    if [ $file_count -gt 0 ]; then
        log_success "Cleaned up $file_count old file(s)"
    else
        log_info "No files older than $days days found"
    fi

    return 0
}

################################################################################
# Function: compress_directory
# Description: Compress a directory or file
# Arguments: $1 - Path to compress
# Returns: 0 on success, 1 on failure
################################################################################
compress_directory() {
    local source_path="$1"
    local compressed_file="${source_path}.tar.gz"

    # Validate source path
    if [ ! -e "$source_path" ]; then
        log_error "Path does not exist: $source_path"
        return 1
    fi

    # Check if compressed file already exists
    if [ -f "$compressed_file" ]; then
        log_warning "Compressed file already exists: $compressed_file"
        read -p "Overwrite? (y/n): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            log_info "Compression cancelled"
            return 1
        fi
    fi

    log_info "Compressing: $source_path"

    if tar -czf "$compressed_file" -C "$(dirname "$source_path")" "$(basename "$source_path")" 2>/dev/null; then
        local original_size
        original_size=$(du -sh "$source_path" | cut -f1)
        local compressed_size
        compressed_size=$(du -h "$compressed_file" | cut -f1)

        log_success "Compression completed: $compressed_file"
        log_info "Original size: $original_size | Compressed size: $compressed_size"
        return 0
    else
        log_error "Failed to compress: $source_path"
        return 1
    fi
}

################################################################################
# Function: check_disk_usage
# Description: Display disk usage for a specified path
# Arguments: $1 - Path to check
################################################################################
check_disk_usage() {
    local path="$1"

    if [ ! -e "$path" ]; then
        log_error "Path does not exist: $path"
        return 1
    fi

    echo ""
    echo "=============================================================================="
    echo "Disk Usage Report for: $path"
    echo "=============================================================================="
    echo ""

    # Overall disk usage
    du -h --max-depth=1 "$path" 2>/dev/null | sort -hr

    echo ""
    echo "Total size:"
    du -sh "$path" 2>/dev/null

    echo ""
    echo "=============================================================================="
    echo ""
}
