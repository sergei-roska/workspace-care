#!/usr/bin/env bash
set -euo pipefail

# worktree_mgr.sh
# Manages isolated sibling Git worktrees for parallel feature development
# and multi-agent (e.g. Antigravity agy CLI) experiments without stashing.

SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
source "$SCRIPT_DIR/lib/common.sh"

SUBCMD="${1:-}"
JSON_OUTPUT=false
DRY_RUN=false

usage() {
    printf '%s\n' \
        "Usage: $(get_basename "$0") <COMMAND> [ARGS] [OPTIONS]" \
        "" \
        "Manages sibling Git worktrees for parallel tasks & AI subagent experiments." \
        "" \
        "Commands:" \
        "  create <branch> [base]   Create sibling worktree ../<repo>-wt-<slug> on branch" \
        "  list [--json]            List active worktrees for this repository" \
        "  remove <branch>          Remove sibling worktree for branch" \
        "  prune                    Clean up stale git worktree metadata" \
        "" \
        "Options:" \
        "  --dry-run                Preview git worktree commands without executing" \
        "  --json                   Machine-readable JSON output (for list)" \
        "  -h, --help               Show this help message"
}

if [[ -z "$SUBCMD" || "$SUBCMD" == "-h" || "$SUBCMD" == "--help" ]]; then
    usage
    exit 0
fi
shift

ARGS=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --json)    JSON_OUTPUT=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        -h|--help) usage; exit 0 ;;
        -*)
            log_error "Unknown option: $1"
            usage >&2
            exit 1
            ;;
        *)
            ARGS+=("$1")
            shift
            ;;
    esac
done

require_cmd "git"

if ! REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"; then
    log_error "Not inside a Git repository."
    exit 1
fi

REPO_NAME="$(get_basename "$REPO_ROOT")"
PARENT_DIR="$(get_dirname "$REPO_ROOT")"

slugify_branch() {
    local b="$1"
    printf '%s' "${b//[^a-zA-Z0-9._-]/-}"
}

cmd_create() {
    local branch="${ARGS[0]:-}"
    local base="${ARGS[1]:-HEAD}"

    if [[ -z "$branch" ]]; then
        log_error "Usage: $(get_basename "$0") create <branch> [base]"
        exit 1
    fi

    local slug wt_path
    slug="$(slugify_branch "$branch")"
    wt_path="${PARENT_DIR}/${REPO_NAME}-wt-${slug}"

    if [[ -e "$wt_path" ]]; then
        log_error "Worktree path already exists: $wt_path"
        exit 1
    fi

    if git show-ref --verify --quiet "refs/heads/$branch"; then
        if [[ "$DRY_RUN" == true ]]; then
            printf '[dry-run] git worktree add "%s" "%s"\n' "$wt_path" "$branch"
        else
            git worktree add "$wt_path" "$branch"
            log_ok "Worktree ready at: $wt_path (existing branch '$branch')"
        fi
    else
        if [[ "$DRY_RUN" == true ]]; then
            printf '[dry-run] git worktree add -b "%s" "%s" "%s"\n' "$branch" "$wt_path" "$base"
        else
            git worktree add -b "$branch" "$wt_path" "$base"
            log_ok "Worktree ready at: $wt_path (new branch '$branch' from '$base')"
        fi
    fi
}

cmd_list() {
    if [[ "$JSON_OUTPUT" == false ]]; then
        git worktree list
        return 0
    fi

    local entries=()
    local path="" head="" branch=""
    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ -z "$line" ]]; then
            if [[ -n "$path" ]]; then
                entries+=("{\"path\":\"$(json_escape "$path")\",\"head\":\"$(json_escape "$head")\",\"branch\":\"$(json_escape "$branch")\"}")
                path="" head="" branch=""
            fi
            continue
        fi
        case "$line" in
            worktree\ *) path="${line#worktree }" ;;
            HEAD\ *)     head="${line#HEAD }" ;;
            branch\ *)   branch="${line#branch refs/heads/}" ;;
            detached)    branch="detached" ;;
        esac
    done < <(git worktree list --porcelain; printf '\n')

    printf '['
    local i
    for i in "${!entries[@]}"; do
        (( i > 0 )) && printf ','
        printf '%s' "${entries[$i]}"
    done
    printf ']\n'
}

cmd_remove() {
    local branch="${ARGS[0]:-}"
    if [[ -z "$branch" ]]; then
        log_error "Usage: $(get_basename "$0") remove <branch>"
        exit 1
    fi

    local slug wt_path
    slug="$(slugify_branch "$branch")"
    wt_path="${PARENT_DIR}/${REPO_NAME}-wt-${slug}"

    if [[ "$DRY_RUN" == true ]]; then
        printf '[dry-run] git worktree remove "%s"\n' "$wt_path"
    else
        git worktree remove "$wt_path"
        log_ok "Removed worktree: $wt_path"
    fi
}

cmd_prune() {
    if [[ "$DRY_RUN" == true ]]; then
        printf '[dry-run] git worktree prune -v\n'
    else
        git worktree prune -v
        log_ok "Pruned stale worktree metadata."
    fi
}

case "$SUBCMD" in
    create) cmd_create ;;
    list)   cmd_list ;;
    remove) cmd_remove ;;
    prune)  cmd_prune ;;
    *)
        log_error "Unknown command: $SUBCMD"
        usage >&2
        exit 1
        ;;
esac
