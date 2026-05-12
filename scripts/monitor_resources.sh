#!/bin/bash
# Resource monitor using Pure Bash techniques.

# Source the common library
source "$(dirname "$0")/lib/common.sh"

log_info "Gathering Resource Statistics..."

printf -- "================================\n"
printf "Uptime:    %s\n" "$(get_uptime)"
printf "CPU Load:  %s\n" "$(get_cpu_load)"
printf -- "--------------------------------\n"
printf "Memory Info:\n"
get_mem_info
printf -- "--------------------------------\n"

# Disk usage - using 'df' as it's the most reliable across systems, 
# but filtering for the current workspace's partition.
if check_bin "df"; then
    printf "Disk Usage (Home):\n"
    df -h /home | awk 'NR==2 {printf "Used: %s, Free: %s, Cap: %s\n", $3, $4, $5}'
fi

printf -- "================================\n"
log_info "Done."
