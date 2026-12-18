#!/usr/bin/env bash
set -euo pipefail

# organize_downloads.sh
# Organizes files in a target directory by their extensions using pure bash.
# No external dependencies like find, awk, grep.

target_dir="${1:-$HOME/Downloads}"

# Ensure target directory exists
if [[ ! -d "$target_dir" ]]; then
    printf "Error: Directory '%s' does not exist.\n" "$target_dir" >&2
    exit 1
fi

# Store script name for exclusion
script_name="${0##*/}"

# Change to the target directory to simplify file paths
cd "$target_dir" || exit 1

printf "Organizing files in %s...\n" "$PWD"

# Enable nullglob so the loop won't execute if no files match
shopt -s nullglob

# Iterate over all files in the directory
for file in *; do
    # Skip directories
    [[ -d "$file" ]] && continue

    # Skip if it's the script itself
    [[ "$file" == "$script_name" ]] && continue

    # Check if file has an extension
    if [[ "$file" == *.* ]]; then
        ext="${file##*.}"
        # Lowercase the extension for consistency (bash 4+)
        ext="${ext,,}"
    else
        ext="misc"
    fi

    # Create directory for the extension if it doesn't exist
    [[ -d "$ext" ]] || mkdir -p "$ext"

    # Move the file
    mv -- "$file" "$ext/"
    printf "Moved '%s' to '%s/'\n" "$file" "$ext"
done

shopt -u nullglob

printf "Done organizing.\n"
