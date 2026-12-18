#!/usr/bin/env bash
# Pure Bash Bible Common Library
# No external dependencies (sed, awk, cat, grep) used where possible.

# Usage: trim_string "   string   "
trim_string() {
    : "${1#"${1%%[![:space:]]*}"}"
    : "${_%"${_##*[![:space:]]}"}"
    printf '%s\n' "$_"
}

# Usage: file_to_string "path/to/file"
file_to_string() {
    printf '%s\n' "$(< "$1")"
}

# Usage: get_basename "path/to/file.txt"
get_basename() {
    printf '%s\n' "${1##*/}"
}

# Usage: get_dirname "path/to/file.txt"
get_dirname() {
    if [[ "$1" == */* ]]; then
        printf '%s\n' "${1%/*}"
    else
        printf '.\n'
    fi
}

# Usage: check_bin "git"
check_bin() {
    command -v "$1" >/dev/null 2>&1
}

# Usage: get_current_date "%Y-%m-%d"
get_current_date() {
    printf "%(${1:-%Y-%m-%d})T\n" "-1"
}

# Usage: get_cpu_load
get_cpu_load() {
    local load1 load5 load15 _
    read -r load1 load5 load15 _ < /proc/loadavg
    printf "1m: %s, 5m: %s, 15m: %s\n" "$load1" "$load5" "$load15"
}

# Usage: get_mem_info
get_mem_info() {
    local name value unit
    local total=0 free=0 avail=0 swap_total=0 swap_free=0
    while read -r name value unit; do
        case "$name" in
            MemTotal:) total="$value" ;;
            MemFree:) free="$value" ;;
            MemAvailable:) avail="$value" ;;
            SwapTotal:) swap_total="$value" ;;
            SwapFree:) swap_free="$value" ;;
        esac
    done < /proc/meminfo
    printf "Total: %s KB, Free: %s KB, Available: %s KB\n" "$total" "$free" "$avail"
    printf "Swap: %s/%s KB Free\n" "$swap_free" "$swap_total"
}

# Usage: get_uptime
get_uptime() {
    local up _ total_seconds days hours mins
    read -r up _ < /proc/uptime
    # Integer division for total seconds
    total_seconds=${up%.*}
    days=$((total_seconds / 86400))
    hours=$(( (total_seconds % 86400) / 3600 ))
    mins=$(( (total_seconds % 3600) / 60 ))
    printf "%sd %sh %sm\n" "$days" "$hours" "$mins"
}

# Usage: log_info "Message"
log_info() {
    printf "\e[1;34m[INFO]\e[0m %s\n" "$1"
}

# Usage: log_ok "Message"
log_ok() {
    printf "\e[1;32m[OK]\e[0m   %s\n" "$1"
}

# Usage: log_warn "Message"
log_warn() {
    printf "\e[1;33m[WARN]\e[0m %s\n" "$1" >&2
}

# Usage: log_error "Message"
log_error() {
    printf "\e[1;31m[ERROR]\e[0m %s\n" "$1" >&2
}

# Usage: require_cmd "git"
require_cmd() {
    if ! check_bin "$1"; then
        log_error "Required command '$1' not found."
        return 1
    fi
}

# Usage: json_escape "raw string"
# Pure Bash JSON string escaper (RFC 8259 control chars, backslash, double quote)
json_escape() {
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    s="${s//$'\n'/\\n}"
    s="${s//$'\r'/\\r}"
    s="${s//$'\t'/\\t}"
    printf '%s' "$s"
}

# Usage: human_kb 1536000
# Pure Bash converter from KiB to human-readable MiB/GiB
human_kb() {
    local kb="${1:-0}"
    if (( kb >= 1048576 )); then
        local gb_int=$(( kb / 1048576 ))
        local gb_dec=$(( (kb % 1048576) * 10 / 1048576 ))
        printf '%d.%dG' "$gb_int" "$gb_dec"
    elif (( kb >= 1024 )); then
        local mb_int=$(( kb / 1024 ))
        local mb_dec=$(( (kb % 1024) * 10 / 1024 ))
        printf '%d.%dM' "$mb_int" "$mb_dec"
    else
        printf '%dK' "$kb"
    fi
}
