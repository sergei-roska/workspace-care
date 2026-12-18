#!/usr/bin/env bash
set -euo pipefail

# drupal_care.sh
# Code-First DDEV + Drupal workflow helper for agency and personal projects.
# Provides safe, repeatable commands for status, pre-refactor DB snapshots,
# config-first sync (composer -> updb -> cim -> cr), and health audits.

SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
source "$SCRIPT_DIR/lib/common.sh"

SUBCMD="${1:-}"
DRY_RUN=false
JSON_OUTPUT=false
SNAP_LABEL=""

usage() {
    printf '%s\n' \
        "Usage: $(get_basename "$0") <COMMAND> [OPTIONS]" \
        "" \
        "Code-First helper for DDEV-based Drupal projects (run inside a Drupal repo)." \
        "" \
        "Commands:" \
        "  status              Show DDEV, Drupal core/Drush status, and config drift" \
        "  snapshot [LABEL]    Create timestamped DDEV DB snapshot before risky changes" \
        "  sync                Run Code-First sync: composer install -> updb -> cim -> cr" \
        "  audit               Check config sync status, pending DB updates & composer audit" \
        "  fresh               Clear Drupal caches (drush cr) and show config status" \
        "" \
        "Options:" \
        "  --dry-run           Preview commands without executing mutating actions" \
        "  --json              Machine-readable JSON output (supported by status)" \
        "  -h, --help          Show this help message"
}

if [[ -z "$SUBCMD" || "$SUBCMD" == "-h" || "$SUBCMD" == "--help" ]]; then
    usage
    exit 0
fi
shift

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run) DRY_RUN=true; shift ;;
        --json)    JSON_OUTPUT=true; shift ;;
        -h|--help) usage; exit 0 ;;
        -*)
            log_error "Unknown option: $1"
            usage >&2
            exit 1
            ;;
        *)
            SNAP_LABEL="$1"
            shift
            ;;
    esac
done

run_step() {
    if [[ "$DRY_RUN" == true ]]; then
        printf '[dry-run] %s\n' "$*"
    else
        log_info "Running: $*"
        "$@"
    fi
}

ensure_ddev_project() {
    if [[ "$DRY_RUN" == false ]]; then
        require_cmd "ddev"
    fi
    if [[ ! -d ".ddev" ]]; then
        log_error "No .ddev/ directory found in $PWD. Run this inside a DDEV Drupal project."
        exit 1
    fi
}

cmd_status() {
    ensure_ddev_project
    if [[ "$DRY_RUN" == true ]]; then
        printf '[dry-run] ddev describe && ddev drush status && ddev drush cst\n'
        return 0
    fi

    if [[ "$JSON_OUTPUT" == true ]]; then
        local ddev_status="unknown"
        local drush_json="{}"
        if check_bin "jq"; then
            ddev_status="$(ddev describe -j 2>/dev/null | jq -r '.raw.status // "unknown"' || printf 'unknown')"
        fi
        drush_json="$(ddev drush status --format=json 2>/dev/null || printf '{}')"
        printf '{"ddev_status":"%s","drush":%s}\n' "$(json_escape "$ddev_status")" "$drush_json"
    else
        log_info "DDEV & Drupal Status:"
        ddev describe
        printf -- "--------------------------------------------------------\n"
        ddev drush status
        printf -- "--------------------------------------------------------\n"
        ddev drush cst || true
    fi
}

cmd_snapshot() {
    ensure_ddev_project
    local stamp name
    stamp="$(get_current_date "%Y%m%d_%H%M%S")"
    if [[ -n "$SNAP_LABEL" ]]; then
        # Sanitize label to safe filename characters
        local safe_label="${SNAP_LABEL//[^a-zA-Z0-9_-]/_}"
        name="${safe_label}_${stamp}"
    else
        name="pre_change_${stamp}"
    fi
    run_step ddev snapshot --name="$name"
    if [[ "$DRY_RUN" == false ]]; then
        log_ok "Snapshot saved: $name (restore with: ddev snapshot restore $name)"
    fi
}

cmd_sync() {
    ensure_ddev_project
    log_info "Starting Code-First Drupal sync..."
    run_step ddev composer install --no-interaction
    run_step ddev drush updb -y
    run_step ddev drush cim -y
    run_step ddev drush cr
    if [[ "$DRY_RUN" == false ]]; then
        log_ok "Drupal sync complete."
    fi
}

cmd_audit() {
    ensure_ddev_project
    log_info "Running Drupal Code-First audit..."
    run_step ddev drush updbst
    run_step ddev drush cst
    run_step ddev composer audit --no-interaction || true
}

cmd_fresh() {
    ensure_ddev_project
    run_step ddev drush cr
    run_step ddev drush cst || true
}

case "$SUBCMD" in
    status)   cmd_status ;;
    snapshot) cmd_snapshot ;;
    sync)     cmd_sync ;;
    audit)    cmd_audit ;;
    fresh)    cmd_fresh ;;
    *)
        log_error "Unknown command: $SUBCMD"
        usage >&2
        exit 1
        ;;
esac
