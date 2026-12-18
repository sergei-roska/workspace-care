#!/usr/bin/env bash
set -euo pipefail

# disk_rescue.sh
# Safe disk diagnostics and emergency cleanup for Ubuntu 26.04 web/Drupal workstations.
# Defaults to --dry-run (read-only audit). Pass --apply to execute cleanup.
# Supports --json output for AI agents (e.g. Google Antigravity agy CLI).

SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
source "$SCRIPT_DIR/lib/common.sh"

APPLY=false
DEEP=false
SCAN_PROJECTS=false
JSON_OUTPUT=false
JOURNAL_DAYS=7

usage() {
    printf '%s\n' \
        "Usage: $(get_basename "$0") [OPTIONS]" \
        "" \
        "Audits and safely reclaims disk space on Ubuntu 26.04 dev workstations." \
        "Runs in dry-run (audit) mode by default." \
        "" \
        "Options:" \
        "  --apply             Execute cleanup actions (default: dry-run audit only)" \
        "  --deep              Also clean Docker build cache/unused images & dev caches" \
        "  --scan-projects     Report heavy node_modules/ and vendor/ dirs in ~/Projects & ~/Workspace" \
        "  --journal-days N    Keep N days of systemd journal logs (default: 7)" \
        "  --json              Emit machine-readable JSON summary (for AI agents)" \
        "  -h, --help          Show this help message"
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --apply)         APPLY=true; shift ;;
        --deep)          DEEP=true; shift ;;
        --scan-projects) SCAN_PROJECTS=true; shift ;;
        --journal-days)  JOURNAL_DAYS="${2:?Missing value for --journal-days}"; shift 2 ;;
        --json)          JSON_OUTPUT=true; shift ;;
        -h|--help)       usage; exit 0 ;;
        *)
            log_error "Unknown option: $1"
            usage >&2
            exit 1
            ;;
    esac
done

get_root_disk_kb() {
    local _ avail_kb pcent
    {
        read -r _
        read -r _ _ _ avail_kb pcent _
    } < <(df -k /)
    printf '%s %s\n' "$avail_kb" "${pcent%\%}"
}

get_root_inode_pct() {
    local _ ipcent
    {
        read -r _
        read -r _ _ _ _ ipcent _
    } < <(df -i /)
    printf '%s' "${ipcent%\%}"
}

dir_size_kb() {
    local path="$1"
    if [[ -d "$path" ]]; then
        local kb _
        read -r kb _ < <(du -sk "$path" 2>/dev/null || printf '0\t%s\n' "$path")
        printf '%s' "${kb:-0}"
    else
        printf '0'
    fi
}

msg() {
    if [[ "$JSON_OUTPUT" == false ]]; then
        log_info "$1"
    fi
}

read -r BEFORE_AVAIL_KB BEFORE_USED_PCT < <(get_root_disk_kb)
INODE_USED_PCT="$(get_root_inode_pct)"

APT_KB="$(dir_size_kb /var/cache/apt/archives)"
USER_CACHE_KB="$(dir_size_kb "$HOME/.cache")"
TRASH_KB="$(dir_size_kb "$HOME/.local/share/Trash/files")"
COMPOSER_KB="$(dir_size_kb "$HOME/.composer/cache")"
if [[ "$COMPOSER_KB" -eq 0 ]]; then
    COMPOSER_KB="$(dir_size_kb "$HOME/.cache/composer")"
fi
NPM_KB="$(dir_size_kb "$HOME/.npm")"
PNPM_KB="$(dir_size_kb "$HOME/.cache/pnpm")"
YARN_KB="$(dir_size_kb "$HOME/.cache/yarn")"
PIP_KB="$(dir_size_kb "$HOME/.cache/pip")"

ACTIONS_TAKEN=()
RECORD_ACTION() {
    ACTIONS_TAKEN+=("$1")
}

if [[ "$JSON_OUTPUT" == false ]]; then
    printf -- "========================================================\n"
    if [[ "$APPLY" == true ]]; then
        log_info "Disk Rescue — APPLY mode (deep=$DEEP)"
    else
        log_info "Disk Rescue — DRY-RUN audit (pass --apply to clean)"
    fi
    printf -- "========================================================\n"
    printf "Root '/' Free: %s | Disk Used: %s%% | Inodes Used: %s%%\n" \
        "$(human_kb "$BEFORE_AVAIL_KB")" "$BEFORE_USED_PCT" "$INODE_USED_PCT"
    printf -- "--------------------------------------------------------\n"
    printf "Inspectable Caches:\n"
    printf "  APT archives:      %s\n" "$(human_kb "$APT_KB")"
    printf "  User ~/.cache:     %s\n" "$(human_kb "$USER_CACHE_KB")"
    printf "  User Trash:        %s\n" "$(human_kb "$TRASH_KB")"
    printf "  Composer cache:    %s\n" "$(human_kb "$COMPOSER_KB")"
    printf "  npm cache:         %s\n" "$(human_kb "$NPM_KB")"
    printf "  pnpm/yarn/pip:     %s / %s / %s\n" \
        "$(human_kb "$PNPM_KB")" "$(human_kb "$YARN_KB")" "$(human_kb "$PIP_KB")"
fi

# 1. Systemd journald
if check_bin "journalctl"; then
    if [[ "$JSON_OUTPUT" == false ]]; then
        printf "  Journald usage:    %s\n" "$(journalctl --disk-usage 2>/dev/null || printf 'unavailable')"
    fi
    if [[ "$APPLY" == true ]]; then
        if sudo -n true 2>/dev/null; then
            sudo journalctl --vacuum-time="${JOURNAL_DAYS}d" >/dev/null 2>&1 || true
            RECORD_ACTION "journalctl --vacuum-time=${JOURNAL_DAYS}d"
        else
            [[ "$JSON_OUTPUT" == false ]] && log_warn "Skipping journalctl vacuum (requires sudo)."
        fi
    fi
fi

# 2. APT cache & autoremove
if check_bin "apt-get"; then
    if [[ "$APPLY" == true ]]; then
        if sudo -n true 2>/dev/null; then
            sudo apt-get autoremove -y -qq >/dev/null 2>&1 || true
            sudo apt-get clean >/dev/null 2>&1 || true
            RECORD_ACTION "apt-get autoremove && apt-get clean"
        else
            [[ "$JSON_OUTPUT" == false ]] && log_warn "Skipping apt cleanup (requires sudo)."
        fi
    fi
fi

# 3. Disabled Snap revisions
DISABLED_SNAPS=0
if check_bin "snap"; then
    while read -r snapname _ rev _ _ notes; do
        if [[ "$notes" == *disabled* ]]; then
            ((DISABLED_SNAPS += 1))
            if [[ "$APPLY" == true ]] && sudo -n true 2>/dev/null; then
                sudo snap remove "$snapname" --revision="$rev" >/dev/null 2>&1 || true
                RECORD_ACTION "snap remove $snapname --revision=$rev"
            fi
        fi
    done < <(snap list --all 2>/dev/null || true)
    if [[ "$JSON_OUTPUT" == false ]]; then
        printf "  Disabled snaps:    %d revision(s)\n" "$DISABLED_SNAPS"
    fi
fi

# 4. Docker (safe: never prunes volumes automatically!)
DOCKER_AVAILABLE=false
if check_bin "docker" && docker info >/dev/null 2>&1; then
    DOCKER_AVAILABLE=true
    if [[ "$JSON_OUTPUT" == false ]]; then
        printf -- "--------------------------------------------------------\n"
        printf "Docker Storage:\n"
        docker system df 2>/dev/null || true
    fi
    if [[ "$APPLY" == true ]]; then
        if [[ "$DEEP" == true ]]; then
            docker system prune -af >/dev/null 2>&1 || true
            docker builder prune -af >/dev/null 2>&1 || true
            RECORD_ACTION "docker system prune -af && docker builder prune -af (volumes preserved)"
        else
            docker container prune -f >/dev/null 2>&1 || true
            docker image prune -f >/dev/null 2>&1 || true
            RECORD_ACTION "docker container/image prune -f (dangling only, volumes preserved)"
        fi
    fi
fi

# 5. User Trash & Dev Caches
if [[ "$APPLY" == true ]]; then
    for trash_dir in "$HOME/.local/share/Trash/files" "$HOME/.local/share/Trash/info"; do
        if [[ -d "$trash_dir" ]]; then
            shopt -s dotglob nullglob
            items=("$trash_dir"/*)
            if [[ ${#items[@]} -gt 0 ]]; then
                rm -rf -- "${items[@]}"
                RECORD_ACTION "emptied $trash_dir"
            fi
            shopt -u dotglob nullglob
        fi
    done

    if [[ "$DEEP" == true ]]; then
        if check_bin "composer"; then
            composer clear-cache >/dev/null 2>&1 || true
            RECORD_ACTION "composer clear-cache"
        fi
        if check_bin "npm"; then
            npm cache clean --force >/dev/null 2>&1 || true
            RECORD_ACTION "npm cache clean --force"
        fi
        if check_bin "pnpm"; then
            pnpm store prune >/dev/null 2>&1 || true
            RECORD_ACTION "pnpm store prune"
        fi
        if check_bin "pip"; then
            pip cache purge >/dev/null 2>&1 || true
            RECORD_ACTION "pip cache purge"
        fi
    fi
fi

# 6. Optional scan of heavy project artifacts (report-only, never deletes!)
HEAVY_ARTIFACTS=()
if [[ "$SCAN_PROJECTS" == true ]]; then
    if [[ "$JSON_OUTPUT" == false ]]; then
        printf -- "--------------------------------------------------------\n"
        printf "Heavy Project Artifacts (report-only):\n"
    fi
    for root_dir in "$HOME/Projects" "$HOME/Workspace"; do
        [[ -d "$root_dir" ]] || continue
        while IFS= read -r artifact; do
            [[ -n "$artifact" ]] || continue
            size_kb="$(dir_size_kb "$artifact")"
            HEAVY_ARTIFACTS+=("${size_kb}:${artifact}")
            if [[ "$JSON_OUTPUT" == false ]]; then
                printf "  %8s  %s\n" "$(human_kb "$size_kb")" "$artifact"
            fi
        done < <(find "$root_dir" -maxdepth 4 \( -name "node_modules" -o -name "vendor" \) -type d -prune 2>/dev/null)
    done
fi

read -r AFTER_AVAIL_KB AFTER_USED_PCT < <(get_root_disk_kb)
RECLAIMED_KB=$(( AFTER_AVAIL_KB - BEFORE_AVAIL_KB ))
if (( RECLAIMED_KB < 0 )); then
    RECLAIMED_KB=0
fi

if [[ "$JSON_OUTPUT" == true ]]; then
    printf '{'
    printf '"mode":"%s",' "$([[ "$APPLY" == true ]] && printf 'apply' || printf 'dry-run')"
    printf '"deep":%s,' "$DEEP"
    printf '"root_before_avail_kb":%s,' "$BEFORE_AVAIL_KB"
    printf '"root_after_avail_kb":%s,' "$AFTER_AVAIL_KB"
    printf '"reclaimed_kb":%s,' "$RECLAIMED_KB"
    printf '"root_used_pct":%s,' "$AFTER_USED_PCT"
    printf '"inode_used_pct":%s,' "$INODE_USED_PCT"
    printf '"caches_kb":{"apt":%s,"user_cache":%s,"trash":%s,"composer":%s,"npm":%s,"pnpm":%s,"yarn":%s,"pip":%s},' \
        "$APT_KB" "$USER_CACHE_KB" "$TRASH_KB" "$COMPOSER_KB" "$NPM_KB" "$PNPM_KB" "$YARN_KB" "$PIP_KB"
    printf '"disabled_snap_revisions":%s,' "$DISABLED_SNAPS"
    printf '"docker_available":%s,' "$DOCKER_AVAILABLE"
    printf '"actions_taken":['
    for i in "${!ACTIONS_TAKEN[@]}"; do
        (( i > 0 )) && printf ','
        printf '"%s"' "$(json_escape "${ACTIONS_TAKEN[$i]}")"
    done
    printf ']}\n'
else
    printf -- "========================================================\n"
    if [[ "$APPLY" == true ]]; then
        log_ok "Cleanup complete! Reclaimed ~$(human_kb "$RECLAIMED_KB") | Free: $(human_kb "$AFTER_AVAIL_KB") (${AFTER_USED_PCT}% used)"
    else
        log_info "Audit complete. Run with '--apply' (or '--apply --deep') to reclaim space."
    fi
fi

# Exit code 2 signals high disk pressure (>= 85%) for automation/agents
if (( AFTER_USED_PCT >= 85 || INODE_USED_PCT >= 85 )); then
    exit 2
fi
