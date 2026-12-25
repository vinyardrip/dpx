#!/usr/bin/env bash
# =================================================================
# DPX - DDEV Project eXtend
# Minimum point input (Entry Point / Router)
# =================================================================

# =================================================================
# CHECK ENVIRONMENT (until any code)
# =================================================================

# Reliable check versions Bash (works on macOS and Linux)
# BASH_VERSINFO - built-in array with numerics components versions
if [[ -z "${BASH_VERSINFO[0]:-}" ]] || (( BASH_VERSINFO[0] < 4 )); then
    echo "ERROR: This script requires Bash 4.0 or above." >&2
    echo "Current version: ${BASH_VERSION:-unknown}" >&2
    if [[ "$OSTYPE" == "darwin"* ]]; then
        echo "" >&2
        echo "Hint for macOS:" >&2
        echo "  1. Install modern Bash: brew install bash" >&2
        echo "  2. Add ~/.zshrc or ~/.bash_profile:" >&2
        echo "     export PATH=\"/opt/homebrew/bin:\$PATH\"" >&2
        echo "     # or, for Intel Macs:" >&2
        echo "     export PATH=\"/usr/local/bin:\$PATH\"" >&2
        echo "  3. Restart the terminal or run: source ~/.zshrc" >&2
    fi
    exit 1
fi

# Reset cache path command shell
hash -r 2>/dev/null

# =================================================================
# DEFIN DPX_ROOT (cross-platform)
# =================================================================

dpx_get_root() {
    local source="${BASH_SOURCE[0]:-$0}"

    while [[ -h "$source" ]]; do
        local dir
        dir="$(cd -P "$(dirname "$source")" 2>/dev/null && pwd)" || exit 1
        source="$(readlink "$source")" || exit 1
        [[ "$source" != /* ]] && source="${dir}/${source}"
    done

    local root
    root="$(cd -P "$(dirname "$source")" 2>/dev/null && pwd)" || exit 1

    case "$(basename "$root")" in
        lib|command|tests) root="$(dirname "$root")" ;;
    esac

    echo "$root"
}

DPX_ROOT="$(dpx_get_root)" || exit 1
export DPX_ROOT

# =================================================================
# DOWNLOAD CORE
# =================================================================

if [[ -f "${DPX_ROOT}/lib/core.sh" ]]; then
    source "${DPX_ROOT}/lib/core.sh"
else
    echo "ERROR: Core systems not found in ${DPX_ROOT}/lib/core.sh" >&2
    exit 1
fi

# =================================================================
# HELP
# =================================================================

show_help() {
    local bold="$COLOR_BOLD"
    local reset="$COLOR_RESET"
    local green="$COLOR_GREEN"

    printf '\n'
    print_header "${TOOL_NAME^^} - DDEV Project eXtend"
    print_info "Universal CLI for managing DDEV projects"
    echo ""

    printf '%sUSAGE:%s\n' "$bold" "$reset"
    printf '    %s <command> [options]\n\n' "$TOOL_NAME"

    printf '%sCOMMANDS:%s\n' "$bold" "$reset"
    printf '    %s%-12s%s %s\n' "$green" "new" "$reset" "Scaffold a project (6 CMS/framework types)"
    printf '    %s%-12s%s %s\n' "$green" "new-wp" "$reset" "Alias for new --cms=wordpress"
    printf '    %s%-12s%s %s\n' "$green" "tunnel" "$reset" "Public URL (cloudflare, ngrok, ssh: localhost.run/pinggy)"
    printf '\n%sDATABASE:%s\n' "$bold" "$reset"
    printf '    %s%-20s%s %s\n' "$green" "db pull" "$reset" "Refresh from production (alias: refresh)"
    printf '    %s%-20s%s %s\n' "$green" "db snap" "$reset" "Quick local snapshot (alias: db-snap)"
    printf '    %s%-20s%s %s\n' "$green" "db restore" "$reset" "Restore a local DB backup (alias: db-restore)"
    printf '    %s%-20s%s %s\n' "$green" "db push" "$reset" "Prepare a production export (alias: to-prod)"
    printf '\n%sSITE:%s\n' "$bold" "$reset"
    printf '    %s%-20s%s %s\n' "$green" "site backup" "$reset" "Full files + database backup (alias: backup)"
    printf '    %s%-20s%s %s\n' "$green" "site restore" "$reset" "Restore a full backup archive (alias: restore)"
    printf '    %s%-20s%s %s\n' "$green" "site new" "$reset" "Scaffold a project (alias: new)"
    printf '    %s%-20s%s %s\n' "$green" "site migrate" "$reset" "Migrate from Devilbox (alias: migrate)"
    printf '    %s%-20s%s %s\n' "$green" "site deploy" "$reset" "Deploy an existing codebase (alias: deploy)"
    printf '\n%sTOOLS:%s\n' "$bold" "$reset"
    printf '    %s%-12s%s %s\n' "$green" "config" "$reset" "Configuration wizard / --show"
    printf '    %s%-12s%s %s\n' "$green" "ddev" "$reset" "Run any DDEV command for a project"
    printf '    %s%-12s%s %s\n' "$green" "list" "$reset" "List projects"
    printf '    %s%-12s%s %s\n' "$green" "set-php" "$reset" "Change project PHP version"
    printf '    %s%-12s%s %s\n' "$green" "edit" "$reset" "Edit project metadata"
    printf '    %s%-12s%s %s\n' "$green" "info" "$reset" "Environment and configuration report"
    printf '    %s%-12s%s %s\n' "$green" "update" "$reset" "Self-update from Git"
    printf '    %s%-12s%s %s\n\n' "$green" "clean" "$reset" "Remove stale temporary files"

    printf '%sOPTIONS:%s\n' "$bold" "$reset"
    printf '    -h, --help        Show help\n'
    printf '    -v, --version     Show version\n'
    printf '    -y, --yes         Automatically confirm actions\n'
    printf '        --debug       Enable structured execution tracing\n\n'

    printf '%sEXAMPLES:%s\n' "$bold" "$reset"
    printf '    %s list\n' "$TOOL_NAME"
    printf '    %s edit mysite --php-max 8.2\n' "$TOOL_NAME"
    printf '    %s set-php\n' "$TOOL_NAME"
    printf '    %s db snap\n' "$TOOL_NAME"
    printf '    %s to-prod --project-name mysite --prod-url https://mysite.by\n' "$TOOL_NAME"
    printf '    %s tunnel --project-name mysite --provider=cloudflare\n' "$TOOL_NAME"
    printf '    %s update\n' "$TOOL_NAME"
    printf '    %s info\n\n' "$TOOL_NAME"

    printf '%sREQUIREMENT:%s\n' "$bold" "$reset"
    printf '    • Bash >= %s\n' "${MIN_BASH_VERSION:-4.0}"
    printf '    • DDEV >= %s\n' "${MIN_DDEV_VERSION:-1.21.0}"
    printf '    • Docker\n'
}

show_version() {
    print_info "${TOOL_NAME} v${DPX_VERSION}"
    print_info "OS: ${DPX_OS_TYPE} | Bash: ${BASH_VERSION%% *}"
}

show_commands() {
    local bold="$COLOR_BOLD"
    local reset="$COLOR_RESET"
    local green="$COLOR_GREEN"

    printf '%sAvailable commands:%s\n' "$bold" "$reset"
    printf '\n%sDATABASE:%s\n' "$bold" "$reset"
    printf '  %s%-12s%s %s\n' "$green" "db pull" "$reset" "Refresh the local DB from production (alias: refresh)"
    printf '  %s%-12s%s %s\n' "$green" "db snap" "$reset" "Quick local DB snapshot (alias: db-snap)"
    printf '  %s%-12s%s %s\n' "$green" "db restore" "$reset" "Restore a local DB backup (alias: db-restore)"
    printf '  %s%-12s%s %s\n' "$green" "db push" "$reset" "Prepare a production export (alias: to-prod)"
    printf '\n%sSITE:%s\n' "$bold" "$reset"
    printf '  %s%-12s%s %s\n' "$green" "site new" "$reset" "Scaffold a project (alias: new)"
    printf '  %s%-12s%s %s\n' "$green" "site backup" "$reset" "Full files + database backup (alias: backup)"
    printf '  %s%-12s%s %s\n' "$green" "site restore" "$reset" "Restore a full backup archive (alias: restore)"
    printf '  %s%-12s%s %s\n' "$green" "site migrate" "$reset" "Migrate from Devilbox (alias: migrate)"
    printf '  %s%-12s%s %s\n' "$green" "site deploy" "$reset" "Deploy an existing codebase (alias: deploy)"
    printf '\n%sTOOLS:%s\n' "$bold" "$reset"
    printf '  %s%-12s%s %s\n' "$green" "new" "$reset" "Scaffold a project (6 CMS/framework types)"
    printf '  %s%-12s%s %s\n' "$green" "new-wp" "$reset" "Alias for new --cms=wordpress"
    printf '  %s%-12s%s %s\n' "$green" "tunnel" "$reset" "Public URL (cloudflare, ngrok, ssh: localhost.run/pinggy)"
    printf '  %s%-12s%s %s\n' "$green" "config" "$reset" "Configuration wizard / --show"
    printf '  %s%-12s%s %s\n' "$green" "ddev" "$reset" "Run any DDEV command for a project"
    printf '  %s%-12s%s %s\n' "$green" "list" "$reset" "List projects"
    printf '  %s%-12s%s %s\n' "$green" "set-php" "$reset" "Change project PHP version"
    printf '  %s%-12s%s %s\n' "$green" "edit" "$reset" "Edit project metadata"
    printf '  %s%-12s%s %s\n' "$green" "info" "$reset" "Environment and configuration report"
    printf '  %s%-12s%s %s\n' "$green" "update" "$reset" "Self-update from Git"
    printf '  %s%-12s%s %s\n' "$green" "clean" "$reset" "Remove stale temporary files"
    printf '\nUse: %s <command> --help\n' "$TOOL_NAME"
}

# =================================================================
# ROUTING COMMAND
# =================================================================

run_command() {
    local command="$1"
    shift || true

    # Two-level namespace: dpx db <sub> / dpx site <sub>
    case "$command" in
        db|site)
            local sub="${1:-}"
            case "$sub" in
                help|-h|--help)
                    domain_usage "$command"
                    return 0
                    ;;
            esac
            [[ $# -gt 0 ]] && shift
            # [FIX P-2] Capture the resolution WITHOUT clobbering $command:
            # on failure it is already blank, and domain_usage needs the
            # ORIGINAL domain (db/site) to print the right usage text.
            local resolved=""
            resolved="$(domain_resolve "$command" "$sub")" || {
                print_error "Unknown ${command} subcommand: ${sub:-<none>}"
                domain_usage "$command"
                return 1
            }
            command="$resolved"
            ;;
    esac

    case "$command" in
        ""|help|-h|--help)
            show_help
            ;;
        version|-v|--version)
            show_version
            ;;
        commands)
            show_commands
            ;;
        list|edit|set-php|deploy|to-prod|db-snap|db-restore|new-wp|new|refresh|migrate|ddev|tunnel|update|info|backup|config|restore|clean)
            local cmd_file="${DPX_ROOT}/commands/${command}.sh"
            [[ -f "$cmd_file" ]] || cmd_file="$(domain_command_file "$command")"
            if [[ -f "$cmd_file" ]]; then
                # Protect from errors syntax in files command
                if ! bash -n "$cmd_file" 2>/dev/null; then
                    print_error "Error syntax in file command: $cmd_file"
                    print_error "Verify script on presence typos"
                    return 1
                fi
                # Dynamic download command — architecture DPX (plugin router)
                # shellcheck disable=SC1090
                source "$cmd_file"
                # Replace hyphens on underscore for named function
                local func_name="cmd_${command//-/_}"
                func_name="${func_name//\//_}"
                if declare -f "$func_name" >/dev/null; then
                    $func_name "$@"
                    local status=$?
                    return $status
                else
                    print_error "Function $func_name not found in $cmd_file"
                    return 1
                fi
            else
                print_error "File command not found: $cmd_file"
                return 1
            fi
            ;;
        *)
            print_error "Unknown command: $command"
            show_commands
            return 1
            ;;
    esac
}

# =================================================================
# POINT INPUT
# =================================================================

main() {
    # Fresh session log: overwrite .dpx/debug.log, everything later appends.
    dpx_init_session_log "$@"

    local command="${1:-help}"
    shift || true

    if [[ "$command" == "--debug" ]]; then
        DPX_DEBUG=1
        export DPX_DEBUG
        command="${1:-help}"
        shift || true
    fi

    # Domain groups: resolve to the canonical command BEFORE global
    # --help stripping so subcommand help texts work as expected.
    # [FIX P-2] A failed resolution must NOT fall through silently to
    # show_help — print the domain usage and exit non-zero instead.
    case "$command" in
        db|site)
            local _dsub="${1:-}"
            local _mapped=""
            case "$_dsub" in
                help|-h|--help)
                    domain_usage "$command"
                    exit 0
                    ;;
            esac
            if _mapped="$(domain_resolve "$command" "$_dsub" 2>/dev/null)"; then
                command="$_mapped"
                shift
            else
                print_error "Unknown ${command} subcommand: ${_dsub:-<none>}"
                domain_usage "$command"
                return 1
            fi
            ;;
    esac

    # Processing call helps for specific command: dpx <cmd> --help
    # Detect --help or -h in ANY argument position
    local help_requested=false
    local clean_args=()

    for arg in "$@"; do
        if [[ "$arg" == "--debug" ]]; then
            DPX_DEBUG=1
            export DPX_DEBUG
        elif [[ "$arg" == "--help" ]] || [[ "$arg" == "-h" ]]; then
            help_requested=true
        else
            clean_args+=("$arg")
        fi
    done

    dpx_debug_enable
    dpx_debug_trace "command.dispatch" "command=$command" "argc=${#clean_args[@]}"

    if [[ "$help_requested" == true ]]; then
        case "$command" in
            ""|help|-h|--help)
                show_help
                exit 0
                ;;
            version|-v|--version)
                show_version
                exit 0
                ;;
            commands)
                show_commands
                exit 0
                ;;
            list|edit|set-php|deploy|to-prod|db-snap|db-restore|new-wp|new|refresh|migrate|ddev|tunnel|update|info|backup|config|restore|clean)
                local cmd_file help_func
                cmd_file="${DPX_ROOT}/commands/${command}.sh"
                [[ -f "$cmd_file" ]] || cmd_file="$(domain_command_file "$command")"

                if [[ ! -f "$cmd_file" ]]; then
                    print_error "Help source not found for command: $command"
                    print_error "Checked: $cmd_file"
                    exit 64
                fi
                if ! bash -n "$cmd_file" 2>/dev/null; then
                    print_error "Syntax error in help source: $cmd_file"
                    exit 64
                fi

                # Dynamic command/help loading — architecture DPX
                # shellcheck disable=SC1090
                source "$cmd_file"
                help_func="show_${command//-/_}_help"
                if ! declare -f "$help_func" >/dev/null; then
                    print_error "Help function $help_func not found in $cmd_file"
                    exit 64
                fi

                "$help_func"
                exit 0
                ;;
            *)
                print_error "No help available for command: $command"
                exit 64
                ;;
        esac
    fi

    # First-run wizard: fires once when the user config file is absent
    # (interactive terminals only; CI/non-tty sessions get a hint).
    case "$command" in
        config|help|-h|--help|version|-v|--version|commands) ;;
        *) config_first_run_hook ;;
    esac

    # Check dependency only for functional command
    if command_requires_ddev "$command"; then
        check_dependencies || return 1
        if [[ "$command" != "clean" ]]; then
            # Recover an interrupted tunnel before dispatching the next
            # command. A failed restore is non-fatal here and keeps the
            # marker for a later retry.
            check_orphaned_snapshot || true
        fi
    fi

    run_command "$command" "${clean_args[@]}"
    local status=$?

    # Non-blocking 24h update notice (respects auto_update_check=false)
    # Must never mask the command status.
    # [FIX P-11] Informational invocations skip the update check entirely:
    # --help/-v/commands runs are read-only by contract and must not hit
    # the network, the git dir or the update cache.
    case "$command" in
        ""|help|-h|--help|version|-v|--version|commands) ;;
        *) update_check_daily || true ;;
    esac

    dpx_debug_trace "command.exit" "command=$command" "status=$status"
    return $status
}

main "$@"
exit $?
