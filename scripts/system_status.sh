#!/bin/bash
# System status script using Pure Bash techniques.

# Source the common library
source "$(dirname "$0")/lib/common.sh"

log_info "Gathering System Status..."

printf -- "--------------------------------\n"
printf "Host:      %s\n" "$HOSTNAME"
printf "OS Type:   %s\n" "$OSTYPE"
printf "Arch:      %s\n" "$HOSTTYPE"
printf "Date:      %s\n" "$(get_current_date "%Y-%m-%d %H:%M:%S")"
printf "Uptime:    %s\n" "$(cut -d. -f1 /proc/uptime) seconds"
printf -- "--------------------------------\n"

if check_bin "git"; then
    log_info "Git is installed."
else
    log_error "Git is NOT found!"
fi

log_info "Done."
