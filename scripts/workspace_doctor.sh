#!/usr/bin/env bash
set -euo pipefail

# workspace_doctor.sh
# Single-command workstation health check for both humans and AI agents (agy CLI).
# Checks OS, disk/inode pressure, RAM, core CLI tools, Docker, DDEV, agy CLI,
# and dual Git/SSH identity configuration (~/Projects vs ~/Workspace).
# Exit codes: 0 = healthy, 2 = warnings found, 1 = critical issue.

SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
source "$SCRIPT_DIR/lib/common.sh"

JSON_OUTPUT=false

usage() {
    printf '%s\n' \
        "Usage: $(get_basename "$0") [OPTIONS]" \
        "" \
        "Runs workstation health checks for Ubuntu 26.04 Code-First development." \
        "" \
        "Options:" \
        "  --json       Emit machine-readable JSON report (ideal for AI agents)" \
        "  -h, --help   Show this help message"
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --json)    JSON_OUTPUT=true; shift ;;
        -h|--help) usage; exit 0 ;;
        *)
            log_error "Unknown option: $1"
            usage >&2
            exit 1
            ;;
    esac
done

CHECKS_JSON=()
WARN_COUNT=0
FAIL_COUNT=0

add_check() {
    local name="$1"
    local status="$2" # ok | warn | fail
    local detail="$3"

    case "$status" in
        warn) ((WARN_COUNT += 1)) ;;
        fail) ((FAIL_COUNT += 1)) ;;
    esac

    CHECKS_JSON+=("{\"name\":\"$(json_escape "$name")\",\"status\":\"$status\",\"detail\":\"$(json_escape "$detail")\"}")

    if [[ "$JSON_OUTPUT" == false ]]; then
        case "$status" in
            ok)   log_ok   "$(printf '%-22s %s' "$name:" "$detail")" ;;
            warn) log_warn "$(printf '%-22s %s' "$name:" "$detail")" ;;
            fail) log_error "$(printf '%-22s %s' "$name:" "$detail")" ;;
        esac
    fi
}

# 1. OS Info
os_pretty="unknown"
if [[ -r /etc/os-release ]]; then
    while IFS='=' read -r k v; do
        if [[ "$k" == "PRETTY_NAME" ]]; then
            v="${v#\"}"
            os_pretty="${v%\"}"
            break
        fi
    done < /etc/os-release
fi
add_check "os" "ok" "$os_pretty (kernel $(uname -r))"

# 2. Disk & Inodes
{
    read -r _
    read -r _ _ _ avail_kb used_pct _
} < <(df -k /)
used_pct="${used_pct%\%}"
{
    read -r _
    read -r _ _ _ _ inode_pct _
} < <(df -i /)
inode_pct="${inode_pct%\%}"

if (( used_pct >= 90 || inode_pct >= 90 )); then
    add_check "disk_root" "fail" "Free $(human_kb "$avail_kb") (disk ${used_pct}%, inodes ${inode_pct}%) — run disk_rescue.sh!"
elif (( used_pct >= 80 || inode_pct >= 80 )); then
    add_check "disk_root" "warn" "Free $(human_kb "$avail_kb") (disk ${used_pct}%, inodes ${inode_pct}%)"
else
    add_check "disk_root" "ok" "Free $(human_kb "$avail_kb") (disk ${used_pct}%, inodes ${inode_pct}%)"
fi

# 3. Memory
mem_total=0
mem_avail=0
while IFS=': ' read -r key val _; do
    case "$key" in
        MemTotal)     mem_total="$val" ;;
        MemAvailable) mem_avail="$val" ;;
    esac
    (( mem_total > 0 && mem_avail > 0 )) && break
done < /proc/meminfo
if (( mem_total > 0 )); then
    avail_pct=$(( (mem_avail * 100) / mem_total ))
    if (( avail_pct < 10 )); then
        add_check "memory" "warn" "Available $(human_kb "$mem_avail") / $(human_kb "$mem_total") (${avail_pct}% free)"
    else
        add_check "memory" "ok" "Available $(human_kb "$mem_avail") / $(human_kb "$mem_total") (${avail_pct}% free)"
    fi
fi

# 4. Core CLI Tools
missing_core=()
for tool in git curl jq rg tmux shellcheck; do
    check_bin "$tool" || missing_core+=("$tool")
done
if [[ ${#missing_core[@]} -eq 0 ]]; then
    add_check "core_cli" "ok" "git, curl, jq, rg, tmux, shellcheck installed"
else
    add_check "core_cli" "warn" "Missing: ${missing_core[*]} (run setup_ubuntu_26.sh)"
fi

# 5. Docker
if check_bin "docker"; then
    if docker info >/dev/null 2>&1; then
        add_check "docker" "ok" "$(docker --version)"
    else
        add_check "docker" "warn" "Docker installed, but daemon unreachable or user lacks docker group"
    fi
else
    add_check "docker" "warn" "Not installed (run setup_ubuntu_26.sh)"
fi

# 6. DDEV
if check_bin "ddev"; then
    add_check "ddev" "ok" "$(ddev --version)"
else
    add_check "ddev" "warn" "Not installed (needed for Drupal/PHP projects; run setup_ubuntu_26.sh)"
fi

# 7. Google Antigravity CLI (agy)
if check_bin "agy"; then
    add_check "agy_cli" "ok" "$(agy --version 2>/dev/null || printf 'installed')"
else
    add_check "agy_cli" "warn" "Not installed on PATH (optional: https://antigravity.google/docs/getting-started/)"
fi

# 8. Dual Git & SSH Identity Check (~/Projects vs ~/Workspace)
if [[ -f "$HOME/.gitconfig-work" && -f "$HOME/.gitconfig-personal" ]]; then
    work_email="$(git config --file "$HOME/.gitconfig-work" user.email 2>/dev/null || true)"
    pers_email="$(git config --file "$HOME/.gitconfig-personal" user.email 2>/dev/null || true)"
    add_check "git_profiles" "ok" "Work: ${work_email:-unset} (~/Projects) | Personal: ${pers_email:-unset} (~/Workspace)"
else
    add_check "git_profiles" "warn" "Dual profiles not configured (run scripts/setup_git_ssh.sh)"
fi

if [[ -f "$HOME/.ssh/id_ed25519_work" && -f "$HOME/.ssh/id_ed25519_personal" ]]; then
    add_check "ssh_keys" "ok" "Both id_ed25519_work and id_ed25519_personal present"
else
    add_check "ssh_keys" "warn" "Dual SSH keys not found (run scripts/setup_git_ssh.sh)"
fi

# Output summary
overall="healthy"
exit_code=0
if (( FAIL_COUNT > 0 )); then
    overall="critical"
    exit_code=1
elif (( WARN_COUNT > 0 )); then
    overall="warnings"
    exit_code=2
fi

if [[ "$JSON_OUTPUT" == true ]]; then
    printf '{"status":"%s","warnings":%d,"failures":%d,"checks":[' "$overall" "$WARN_COUNT" "$FAIL_COUNT"
    for i in "${!CHECKS_JSON[@]}"; do
        (( i > 0 )) && printf ','
        printf '%s' "${CHECKS_JSON[$i]}"
    done
    printf ']}\n'
else
    printf -- "--------------------------------------------------------\n"
    printf "Overall: %s (warnings: %d, failures: %d)\n" "$overall" "$WARN_COUNT" "$FAIL_COUNT"
fi

exit "$exit_code"
