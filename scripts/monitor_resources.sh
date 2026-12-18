#!/usr/bin/env bash
set -euo pipefail
# Resource monitor using Pure Bash techniques.

# Source the common library
SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
source "$SCRIPT_DIR/lib/common.sh"

log_info "Gathering Resource Statistics..."

printf -- "================================\n"
printf "Uptime:    %s\n" "$(get_uptime)"
printf "CPU Load:  %s\n" "$(get_cpu_load)"
printf -- "--------------------------------\n"
printf "Memory Info:\n"
get_mem_info
printf -- "--------------------------------\n"

# Disk usage - using 'df' as it's the most reliable across systems, 
# parsed in pure bash without awk.
if check_bin "df"; then
    printf "Disk Usage (Home):\n"
    {
        read -r _
        read -r _ _ used avail pcent _
    } < <(df -h /home)
    printf "Used: %s, Free: %s, Cap: %s\n" "$used" "$avail" "$pcent"
fi

printf -- "================================\n"
log_info "Done."
