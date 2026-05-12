#!/bin/bash
# Backup script to archive workspace configuration.

# Source the common library
source "$(dirname "$0")/lib/common.sh"

backup_dir="$(dirname "$0")/../backups"
mkdir -p "$backup_dir"

timestamp=$(get_current_date "%Y%m%d_%H%M%S")
backup_file="$backup_dir/workspace_backup_$timestamp.tar.gz"

log_info "Creating workspace backup at $backup_file..."

# Define what to include in the backup
include_dirs=("scripts" "prompts")

# Navigate to project root
cd "$(dirname "$0")/.." || exit

# Create the archive
if check_bin "tar"; then
    tar -czf "$backup_file" "${include_dirs[@]}"
    log_info "Backup created successfully."
else
    log_error "tar command NOT found! Backup failed."
fi

log_info "Done."
