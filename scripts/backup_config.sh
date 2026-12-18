#!/usr/bin/env bash
set -euo pipefail
# Backup script to archive workspace configuration.

# Source the common library
SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
source "$SCRIPT_DIR/lib/common.sh"

backup_dir="$SCRIPT_DIR/../backups"
mkdir -p "$backup_dir"

timestamp=$(get_current_date "%Y%m%d_%H%M%S")
backup_file="$backup_dir/workspace_backup_$timestamp.tar.gz"

log_info "Creating workspace backup at $backup_file..."

# Define what to include in the backup
include_dirs=("scripts" "prompts")

# Navigate to project root
cd "$SCRIPT_DIR/.." || exit 1

# Create the archive
if check_bin "tar"; then
    tar -czf "$backup_file" "${include_dirs[@]}"
    log_info "Backup created successfully."
else
    log_error "tar command NOT found! Backup failed."
fi

log_info "Done."
