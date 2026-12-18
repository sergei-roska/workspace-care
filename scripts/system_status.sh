#!/usr/bin/env bash
set -euo pipefail
# System status script using Pure Bash techniques.

# Source the common library
SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
source "$SCRIPT_DIR/lib/common.sh"

log_info "Gathering System Status..."

printf -- "--------------------------------\n"
printf "Host:      %s\n" "$HOSTNAME"
printf "OS Type:   %s\n" "$OSTYPE"
printf "Arch:      %s\n" "$HOSTTYPE"
printf "Date:      %s\n" "$(get_current_date "%Y-%m-%d %H:%M:%S")"
printf "Uptime:    %s\n" "$(get_uptime)"
printf -- "--------------------------------\n"

if check_bin "git"; then
    log_info "Git is installed."
else
    log_error "Git is NOT found!"
fi

log_info "Done."
