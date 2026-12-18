#!/usr/bin/env bash
set -euo pipefail

# clean_cache.sh
# Cleans specified directories safely using bash array and parameter expansion.
# This script does not use 'find', 'xargs', etc.

# Define directories to clean (user specific)
directories=(
    "$HOME/.cache"
    "$HOME/.local/share/Trash/files"
    "$HOME/.local/share/Trash/info"
)

# Function to count items in a directory without 'wc'
count_items() {
    # Usage: count_items /path/to/dir
    # Enables dotglob to count hidden files as well
    shopt -s dotglob nullglob
    local items=("$1"/*)
    printf '%s' "${#items[@]}"
    shopt -u dotglob nullglob
}

printf "Starting cache cleanup...\n"

total_deleted=0

for dir in "${directories[@]}"; do
    # Check if directory exists
    if [[ ! -d "$dir" ]]; then
        printf "Skipping '%s': Directory does not exist.\n" "$dir"
        continue
    fi

    # Count files before
    count=$(count_items "$dir")

    # If empty, skip
    if (( count == 0 )); then
        printf "Skipping '%s': Directory is empty.\n" "$dir"
        continue
    fi

    printf "Cleaning '%s' (%s items)...\n" "$dir" "$count"

    # We use a subshell to avoid changing the script's working directory
    # or manually cd'ing back and forth
    (
        cd "$dir" || exit 1
        shopt -s dotglob nullglob
        # Recursively remove all contents
        # rm -rf is external, but generating the list of files avoids find/xargs
        for item in *; do
            # Safety check: avoid deleting . or ..
            [[ "$item" == "." || "$item" == ".." ]] && continue
            rm -rf -- "$item"
        done
    )

    # Add to total count
    ((total_deleted += count))
done

printf "Cleanup complete. Removed %s items across selected directories.\n" "$total_deleted"
