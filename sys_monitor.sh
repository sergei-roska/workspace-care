#!/usr/bin/env bash
set -euo pipefail

# sys_monitor.sh
# A lightweight system monitor reading directly from /proc
# without using external processes like cat, grep, awk.

printf "System Monitor\n"
printf "%s\n" "--------------"

# 1. Uptime
# Read the first value from /proc/uptime using 'read'
if read -r uptime_sec _ < /proc/uptime; then
    # uptime_sec contains decimals, we truncate using parameter expansion
    uptime_sec="${uptime_sec%%.*}"
    
    # Simple math to format uptime
    days=$((uptime_sec / 86400))
    hours=$(( (uptime_sec % 86400) / 3600 ))
    mins=$(( (uptime_sec % 3600) / 60 ))
    secs=$((uptime_sec % 60))

    printf "Uptime: %d days, %02d:%02d:%02d\n" "$days" "$hours" "$mins" "$secs"
fi

# 2. Load Average
# Read directly from /proc/loadavg
if read -r load1 load5 load15 _ < /proc/loadavg; then
    printf "Load Average: %s (1m), %s (5m), %s (15m)\n" "$load1" "$load5" "$load15"
fi

# 3. Memory Usage
# Loop over /proc/meminfo to find MemTotal and MemAvailable
mem_total=0
mem_avail=0

while IFS=': ' read -r key val _; do
    case "$key" in
        MemTotal)
            mem_total="$val"
            ;;
        MemAvailable)
            mem_avail="$val"
            ;;
    esac
    
    # Break early once we have both values
    [[ -n "$mem_total" && -n "$mem_avail" && "$mem_total" != "0" && "$mem_avail" != "0" ]] && break
done < /proc/meminfo

if (( mem_total > 0 && mem_avail > 0 )); then
    # Calculate used memory in kB
    ((mem_used=mem_total-mem_avail))

    # Convert to MB for readability
    ((mem_total_mb=mem_total/1024))
    ((mem_used_mb=mem_used/1024))
    
    # Calculate percentage
    ((mem_pct=(mem_used*100)/mem_total))

    printf "Memory Usage: %d MB / %d MB (%d%%)\n" "$mem_used_mb" "$mem_total_mb" "$mem_pct"
fi

printf "%s\n" "--------------"
