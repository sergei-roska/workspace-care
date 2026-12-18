#!/usr/bin/env bash
set -euo pipefail
# Git sweep script to check status of all git repos in the workspace.

# Source the common library
SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
source "$SCRIPT_DIR/lib/common.sh"

log_info "Searching for git repositories..."

# Store repositories found
shopt -s globstar nullglob
repos=(**/.git/)
shopt -u globstar nullglob

if [[ ${#repos[@]} -eq 0 ]]; then
    log_info "No git repositories found in this directory."
    exit 0
fi

log_info "Found ${#repos[@]} repository/repositories."
printf -- "--------------------------------\n"

for repo_dir in "${repos[@]}"; do
    repo_path="${repo_dir%/.git/}"
    repo_name=$(get_basename "$repo_path")
    
    # Change to repo directory
    (
        cd "$repo_path" || exit 1
        status=$(git status --short 2>/dev/null || true)
        if [[ -n "$status" ]]; then
            printf "\e[1;33m[CHANGES]\e[0m %s\n" "$repo_name"
            printf "%s\n" "$status"
        else
            printf "\e[1;32m[CLEAN]\e[0m   %s\n" "$repo_name"
        fi
    )
    printf -- "--------------------------------\n"
done

log_info "Git sweep complete."
