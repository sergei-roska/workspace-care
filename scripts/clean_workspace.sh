#!/bin/bash
# Workspace cleaner using Pure Bash techniques.

# Source the common library
source "$(dirname "$0")/lib/common.sh"

log_info "Starting workspace cleanup..."

# Cleanup current directory of some common temporary patterns
cleanup_patterns=("*.log" "*.tmp" "*~" ".DS_Store")

for pattern in "${cleanup_patterns[@]}"; do
    shopt -s nullglob
    files=($pattern)
    if [ ${#files[@]} -gt 0 ]; then
        log_info "Cleaning up $pattern files..."
        rm -v $pattern 2>/dev/null
    fi
    shopt -u nullglob
done

# Optional: Cleanup empty directories in the current folder
# (Uses bash's globbing to avoid 'find')
cleanup_empty_dirs() {
    shopt -s nullglob
    for dir in */; do
        # Check if dir is empty (only has itself and parent)
        contents=("$dir"/*)
        if [ ${#contents[@]} -eq 0 ]; then
            log_info "Removing empty directory: $dir"
            rmdir "$dir"
        fi
    done
    shopt -u nullglob
}

# Cleanup old backups (older than 7 days)
cleanup_old_backups() {
    backup_dir="$(dirname "$0")/../backups"
    if [ -d "$backup_dir" ]; then
        log_info "Checking for old backups..."
        # In Pure Bash, we could use file modified time, 
        # but 'find' is much more straightforward for age-based cleaning.
        if check_bin "find"; then
            find "$backup_dir" -name "*.tar.gz" -type f -mtime +7 -exec rm -v {} \;
        fi
    fi
}

cleanup_empty_dirs
cleanup_old_backups

log_info "Cleanup complete."
