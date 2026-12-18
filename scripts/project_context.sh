#!/usr/bin/env bash
set -euo pipefail

# project_context.sh
# Generates a compact, token-efficient context snapshot of any web/Drupal/Node/Docker project.
# Designed to give AI coding agents (e.g. Google Antigravity agy CLI) or humans instant
# orientation when switching between projects.

SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
source "$SCRIPT_DIR/lib/common.sh"

TARGET_DIR="."
JSON_OUTPUT=false

usage() {
    printf '%s\n' \
        "Usage: $(get_basename "$0") [OPTIONS] [DIR]" \
        "" \
        "Prints a compact project overview (stack, git status, scripts, DDEV status)." \
        "" \
        "Options:" \
        "  --json       Emit machine-readable JSON output" \
        "  -h, --help   Show this help message"
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --json)    JSON_OUTPUT=true; shift ;;
        -h|--help) usage; exit 0 ;;
        -*)
            log_error "Unknown option: $1"
            usage >&2
            exit 1
            ;;
        *)
            TARGET_DIR="$1"
            shift
            ;;
    esac
done

if [[ ! -d "$TARGET_DIR" ]]; then
    log_error "Directory not found: $TARGET_DIR"
    exit 1
fi

ABS_DIR="$(cd "$TARGET_DIR" && pwd)"
PROJECT_NAME="$(get_basename "$ABS_DIR")"

# Detect stack markers
STACKS=()
[[ -d "$ABS_DIR/.ddev" ]] && STACKS+=("ddev")
if [[ -f "$ABS_DIR/composer.json" ]]; then
    STACKS+=("composer")
    composer_content="$(< "$ABS_DIR/composer.json")"
    if [[ "$composer_content" == *"drupal/core"* ]]; then
        STACKS+=("drupal")
    fi
fi
[[ -f "$ABS_DIR/package.json" ]] && STACKS+=("node")
[[ -f "$ABS_DIR/docker-compose.yml" || -f "$ABS_DIR/compose.yaml" || -f "$ABS_DIR/docker-compose.yaml" ]] && STACKS+=("docker-compose")
[[ -f "$ABS_DIR/Makefile" ]] && STACKS+=("make")
[[ -f "$ABS_DIR/AGENTS.md" ]] && STACKS+=("agents-md")
shopt -s nullglob
sh_files=("$ABS_DIR"/*.sh "$ABS_DIR"/scripts/*.sh)
shopt -u nullglob
if [[ ${#sh_files[@]} -gt 0 ]]; then
    STACKS+=("bash")
fi

# Git metadata
IS_GIT=false
GIT_BRANCH=""
GIT_REMOTE=""
GIT_EMAIL=""
GIT_DIRTY_COUNT=0
RECENT_COMMITS=()

if check_bin "git" && git -C "$ABS_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    IS_GIT=true
    GIT_BRANCH="$(git -C "$ABS_DIR" branch --show-current 2>/dev/null || printf 'detached')"
    GIT_REMOTE="$(git -C "$ABS_DIR" remote get-url origin 2>/dev/null || true)"
    GIT_EMAIL="$(git -C "$ABS_DIR" config user.email 2>/dev/null || true)"
    while IFS= read -r line; do
        [[ -n "$line" ]] && ((GIT_DIRTY_COUNT += 1))
    done < <(git -C "$ABS_DIR" status --porcelain 2>/dev/null || true)
    while IFS= read -r line; do
        [[ -n "$line" ]] && RECENT_COMMITS+=("$line")
    done < <(git -C "$ABS_DIR" log -n 5 --oneline 2>/dev/null || true)
fi

# Extract available task runners / scripts (via jq if present)
COMPOSER_SCRIPTS=()
NODE_SCRIPTS=()
if check_bin "jq"; then
    if [[ -f "$ABS_DIR/composer.json" ]]; then
        while IFS= read -r s; do
            [[ -n "$s" ]] && COMPOSER_SCRIPTS+=("$s")
        done < <(jq -r '.scripts // {} | keys[]' "$ABS_DIR/composer.json" 2>/dev/null || true)
    fi
    if [[ -f "$ABS_DIR/package.json" ]]; then
        while IFS= read -r s; do
            [[ -n "$s" ]] && NODE_SCRIPTS+=("$s")
        done < <(jq -r '.scripts // {} | keys[]' "$ABS_DIR/package.json" 2>/dev/null || true)
    fi
fi

# DDEV status if present
DDEV_STATUS="not-configured"
if [[ -d "$ABS_DIR/.ddev" ]]; then
    if check_bin "ddev"; then
        if ddev_out="$(cd "$ABS_DIR" && ddev describe -j 2>/dev/null)" && check_bin "jq"; then
            DDEV_STATUS="$(printf '%s' "$ddev_out" | jq -r '.raw.status // "unknown"' 2>/dev/null || printf 'unknown')"
        else
            DDEV_STATUS="configured (ddev not running or unreachable)"
        fi
    else
        DDEV_STATUS="configured (ddev CLI missing)"
    fi
fi

print_json_array() {
    local -a arr=("$@")
    printf '['
    local i
    for i in "${!arr[@]}"; do
        (( i > 0 )) && printf ','
        printf '"%s"' "$(json_escape "${arr[$i]}")"
    done
    printf ']'
}

if [[ "$JSON_OUTPUT" == true ]]; then
    printf '{'
    printf '"project":"%s",' "$(json_escape "$PROJECT_NAME")"
    printf '"path":"%s",' "$(json_escape "$ABS_DIR")"
    printf '"stack":'
    print_json_array "${STACKS[@]}"
    printf ',"ddev_status":"%s",' "$(json_escape "$DDEV_STATUS")"
    printf '"git":{"enabled":%s,"branch":"%s","remote":"%s","user_email":"%s","dirty_files":%d,"recent_commits":' \
        "$IS_GIT" "$(json_escape "$GIT_BRANCH")" "$(json_escape "$GIT_REMOTE")" \
        "$(json_escape "$GIT_EMAIL")" "$GIT_DIRTY_COUNT"
    print_json_array "${RECENT_COMMITS[@]}"
    printf '},"composer_scripts":'
    print_json_array "${COMPOSER_SCRIPTS[@]}"
    printf ',"node_scripts":'
    print_json_array "${NODE_SCRIPTS[@]}"
    printf '}\n'
else
    printf '# Project Context: %s\n\n' "$PROJECT_NAME"
    printf -- '- **Path:** `%s`\n' "$ABS_DIR"
    printf -- '- **Stack:** %s\n' "${STACKS[*]:-unknown}"
    printf -- '- **DDEV:** %s\n' "$DDEV_STATUS"
    if [[ "$IS_GIT" == true ]]; then
        printf -- '- **Git:** branch `%s` | dirty files: %d | email: `%s`\n' \
            "$GIT_BRANCH" "$GIT_DIRTY_COUNT" "${GIT_EMAIL:-unset}"
        [[ -n "$GIT_REMOTE" ]] && printf -- '- **Origin:** `%s`\n' "$GIT_REMOTE"
    fi
    if [[ ${#COMPOSER_SCRIPTS[@]} -gt 0 ]]; then
        printf -- '- **Composer scripts:** %s\n' "${COMPOSER_SCRIPTS[*]}"
    fi
    if [[ ${#NODE_SCRIPTS[@]} -gt 0 ]]; then
        printf -- '- **Node scripts:** %s\n' "${NODE_SCRIPTS[*]}"
    fi
    if [[ ${#RECENT_COMMITS[@]} -gt 0 ]]; then
        printf '\n## Recent Commits\n'
        for c in "${RECENT_COMMITS[@]}"; do
            printf -- '- `%s`\n' "$c"
        done
    fi
fi
