#!/usr/bin/env bash
# Project validation for mao-shell. Read-only: it never modifies the repository,
# the system or the user's desktop.

set -euo pipefail

usage() {
    cat <<'EOF'
Usage: scripts/check.sh [options]

Runs the static checks for mao-shell:
  - QML and JavaScript: Qt 6 qmllint, warnings are failures.
  - Shell scripts: bash -n and ShellCheck.
  - Shaders: each assets/shaders/*.frag compiles with qsb to exactly its
    committed .qsb (shaders are compiled by hand, see DESIGN_PATTERNS.md).
  - Unit tests: tests/**/tst_*.qml with Qt 6 qmltestrunner, offscreen.
  - Integration tests: tests/integration/*.sh, headless runs of the shell with
    temporary XDG directories.

Options:
  --only LIST          Run only these checks, comma-separated: qmllint, shell,
                       shaders, unit, integration, or the name of one integration test
                       (e.g. wallpaper-service).
  --log FILE           Where the full output is also written (default
                       ${TMPDIR:-/tmp}/mao-shell-check.log, replaced each run).
  --runtime [SECONDS]  Also run the isolated runtime check (scripts/run-nested.sh
                       --check SECONDS --hotplug, default 10). Opens a nested
                       Hyprland window and adds and removes a virtual output on it.
  --dry-run            Print the checks without running them.
  -h, --help           Show this help.

Environment:
  QMLLINT              Path to the Qt 6 qmllint (default /usr/lib/qt6/bin/qmllint).
                       /usr/bin/qmllint is the Qt 5 tool and is not used.
  QMLTESTRUNNER        Path to qmltestrunner (default /usr/lib/qt6/bin/qmltestrunner).
  QSB                  Path to the Qt shader baker (default /usr/lib/qt6/bin/qsb).

Exit status: 0 when every check passes, 1 when any check fails, 2 on usage errors.
EOF
}

runtime_seconds=""
dry_run=0
only=""
log_file="${TMPDIR:-/tmp}/mao-shell-check.log"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --runtime)
            if [[ $# -ge 2 && "$2" =~ ^[0-9]+$ ]]; then
                runtime_seconds="$2"; shift 2
            else
                runtime_seconds=10; shift
            fi
            [[ "$runtime_seconds" -gt 0 ]] || { echo "error: --runtime needs a positive number of seconds" >&2; exit 2; }
            ;;
        --only)
            [[ $# -ge 2 && -n "$2" ]] || { echo "error: --only needs a list of checks" >&2; exit 2; }
            only="$2"; shift 2
            ;;
        --log)
            [[ $# -ge 2 && -n "$2" ]] || { echo "error: --log needs a file" >&2; exit 2; }
            log_file="$2"; shift 2
            ;;
        --dry-run) dry_run=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "error: unknown option: $1" >&2; usage >&2; exit 2 ;;
    esac
done

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -n "$only" ]]; then
    IFS=',' read -ra only_items <<<"$only"
    for item in "${only_items[@]}"; do
        case "$item" in
            qmllint|shell|shaders|unit|integration) ;;
            *) [[ -f "$repo_root/tests/integration/$item.sh" ]] \
                || { echo "error: unknown check for --only: $item" >&2; exit 2; } ;;
        esac
    done
fi

qmllint="${QMLLINT:-/usr/lib/qt6/bin/qmllint}"
qmltestrunner="${QMLTESTRUNNER:-/usr/lib/qt6/bin/qmltestrunner}"
qsb="${QSB:-/usr/lib/qt6/bin/qsb}"
failures=0
passes=0
failed_names=()

# Whether a group (or an integration test name) was selected with --only.
selected() {
    [[ -z "$only" ]] && return 0
    local item
    local -a items
    IFS=',' read -ra items <<<"$only"
    for item in "${items[@]}"; do
        [[ "$item" == "$1" || ( -n "${2:-}" && "$item" == "$2" ) ]] && return 0
    done
    return 1
}

if [[ $dry_run -eq 0 ]]; then
    : >"$log_file" || { echo "error: cannot write the log $log_file" >&2; exit 2; }
    exec > >(tee -a "$log_file") 2>&1
fi

# Run one named check, report PASS/FAIL, and keep going.
run_check() {
    local name="$1"; shift
    if [[ $dry_run -eq 1 ]]; then
        printf '[dry-run] %s: %s\n' "$name" "$*"
        return 0
    fi
    printf '==> %s\n' "$name"
    if "$@"; then
        printf 'PASS %s\n' "$name"
        passes=$((passes + 1))
    else
        printf 'FAIL %s (exit %d)\n' "$name" "$?"
        failures=$((failures + 1))
        failed_names+=("$name")
    fi
}

report_missing() {
    printf 'FAIL %s: %s not found (%s)\n' "$1" "$2" "$3"
    failures=$((failures + 1))
    failed_names+=("$1")
}

# Collect tracked and untracked project files, never .git.
find_files() {
    local pattern="$1"
    find "$repo_root" -path "$repo_root/.git" -prune -o -type f -name "$pattern" -print0 | sort -z
}

mapfile -d '' qml_files < <(find_files '*.qml')
mapfile -d '' js_files < <(find_files '*.js')
mapfile -d '' sh_files < <(find_files '*.sh')

# Quickshell resolves `import qs.<dir>` from the shell directory at runtime.
# qmllint does not, so build the same layout Quickshell's tooling VFS uses: a
# `qs/<dir>/qmldir` per importable directory, with symlinks to the QML files.
# Only directories whose path segments are valid QML identifiers are importable
# (no hyphens); see DESIGN_PATTERNS.md §21.2.
build_qs_imports() {
    local out="$1" dir rel module file base
    mkdir -p "$out/qs"
    printf 'module qs\n' >"$out/qs/qmldir"
    while IFS= read -r -d '' dir; do
        rel="${dir#"$repo_root"/}"
        [[ "$rel" =~ ^[a-z][A-Za-z0-9_]*(/[a-z][A-Za-z0-9_]*)*$ ]] || continue
        module="qs.${rel//\//.}"
        mkdir -p "$out/qs/$rel"
        printf 'module %s\n' "$module" >"$out/qs/$rel/qmldir"
        for file in "$dir"/*.js; do
            [[ -e "$file" ]] && ln -s "$file" "$out/qs/$rel/$(basename "$file")"
        done
        for file in "$dir"/*.qml; do
            [[ -e "$file" ]] || continue
            ln -s "$file" "$out/qs/$rel/$(basename "$file")"
            base="$(basename "$file" .qml)"
            [[ "$base" =~ ^[A-Z] ]] || continue
            if grep -q '^pragma Singleton' "$file"; then
                printf 'singleton %s 1.0 %s.qml\n' "$base" "$base" >>"$out/qs/$rel/qmldir"
            else
                printf '%s 1.0 %s.qml\n' "$base" "$base" >>"$out/qs/$rel/qmldir"
            fi
        done
    done < <(find "$repo_root" \( -path "$repo_root/.git" -o -path "$repo_root/tests" -o -path "$repo_root/ai_docs" \
        -o -path "$repo_root/docs" -o -path "$repo_root/scripts" -o -path "$repo_root/.claude" \) -prune \
        -o -mindepth 1 -type d -print0)
}

# Quickshell.Hyprland only re-exports its submodules (`import` lines in its
# qmldir), which qmllint 6.12.1 no longer follows ("Failed to import"). For the
# linter only, the same module with the submodules' type files listed directly.
build_hyprland_import() {
    local out="$1/Quickshell/Hyprland" module file
    module="$("${QMAKE:-/usr/lib/qt6/bin/qmake}" -query QT_INSTALL_QML 2>/dev/null || true)"
    module="${module:-/usr/lib/qt6/qml}/Quickshell/Hyprland"
    compgen -G "$module/_*/*.qmltypes" >/dev/null || return 0
    mkdir -p "$out"
    printf 'module Quickshell.Hyprland\n' >"$out/qmldir"
    for file in "$module"/_*/*.qmltypes; do
        ln -s "$file" "$out/$(basename "$file")"
        printf 'typeinfo %s\n' "$(basename "$file")" >>"$out/qmldir"
    done
    printf 'depends QtQml\ndepends QtQuick\ndepends Quickshell\n' >>"$out/qmldir"
}

# --- QML and JavaScript ---------------------------------------------------------

if ! selected qmllint; then
    :
elif [[ ! -x "$qmllint" ]]; then
    report_missing "qmllint" "$qmllint" "provided by qt6-declarative"
elif [[ ${#qml_files[@]} -eq 0 && ${#js_files[@]} -eq 0 ]]; then
    printf 'SKIP qmllint: no QML or JavaScript files\n'
else
    import_dir=""
    if [[ $dry_run -eq 0 ]]; then
        import_dir="$(mktemp -d "${TMPDIR:-/tmp}/mao-shell-lint.XXXXXX")"
        trap 'rm -rf "$import_dir"' EXIT
        build_qs_imports "$import_dir"
        build_hyprland_import "$import_dir"
    fi
    # Files in importable directories are linted through the generated tree, so
    # qmllint sees the qmldir (and its singleton declarations) for their own
    # directory. Messages for them show the generated path, which mirrors the
    # repository layout under qs/.
    lint_files=()
    for file in "${qml_files[@]}" "${js_files[@]}"; do
        rel="${file#"$repo_root"/}"
        if [[ -n "$import_dir" && -e "$import_dir/qs/$rel" ]]; then
            lint_files+=("$import_dir/qs/$rel")
        else
            lint_files+=("$file")
        fi
    done
    run_check "qmllint (${#qml_files[@]} QML, ${#js_files[@]} JS)" \
        "$qmllint" --max-warnings 0 -I "${import_dir:-<generated qs import dir>}" "${lint_files[@]}"
fi

# --- Shell scripts -----------------------------------------------------------------

if ! selected shell; then
    :
elif [[ ${#sh_files[@]} -eq 0 ]]; then
    printf 'SKIP shell scripts: none found\n'
else
    for file in "${sh_files[@]}"; do
        run_check "bash -n ${file#"$repo_root"/}" bash -n "$file"
    done
    if command -v shellcheck >/dev/null 2>&1; then
        run_check "shellcheck (${#sh_files[@]} scripts)" shellcheck "${sh_files[@]}"
    else
        report_missing "shellcheck" "shellcheck" "package shellcheck"
    fi
fi

# --- Shaders -------------------------------------------------------------------------

# The committed .qsb must be what qsb makes from the .frag (it is deterministic).
check_shader() {
    local frag="$1" out
    out="$(mktemp)"
    if ! "$qsb" --qt6 -o "$out" "$frag" </dev/null; then
        rm -f "$out"
        return 1
    fi
    if ! cmp -s "$out" "$frag.qsb"; then
        printf '%s.qsb is not the compiled %s: run qsb --qt6 -o %s.qsb %s\n' "${frag##*/}" "${frag##*/}" "${frag##*/}" "${frag##*/}"
        rm -f "$out"
        return 1
    fi
    rm -f "$out"
}

mapfile -d '' shader_files < <(find "$repo_root/assets/shaders" -type f -name '*.frag' -print0 2>/dev/null | sort -z)
if ! selected shaders; then
    :
elif [[ ${#shader_files[@]} -eq 0 ]]; then
    printf 'SKIP shaders: none found\n'
elif [[ ! -x "$qsb" ]]; then
    report_missing "shaders" "$qsb" "provided by qt6-shadertools"
else
    for file in "${shader_files[@]}"; do
        run_check "qsb ${file#"$repo_root"/}" check_shader "$file"
    done
fi

# --- Unit tests ----------------------------------------------------------------------

run_unit_tests() {
    QT_QPA_PLATFORM=offscreen "$qmltestrunner" -silent -input "$repo_root/tests"
}

mapfile -d '' test_files < <(find "$repo_root/tests" -type f -name 'tst_*.qml' -print0 2>/dev/null | sort -z)
if ! selected unit; then
    :
elif [[ ${#test_files[@]} -eq 0 ]]; then
    printf 'SKIP unit tests: no tests/**/tst_*.qml files\n'
elif [[ ! -x "$qmltestrunner" ]]; then
    report_missing "unit tests" "$qmltestrunner" "provided by qt6-declarative"
else
    run_check "unit tests (${#test_files[@]} files, offscreen)" run_unit_tests
fi

# --- Integration tests -----------------------------------------------------------------
# Headless (offscreen) runs of the real shell with temporary XDG directories.
# They never open windows or touch the user's configuration.

mapfile -d '' integration_tests < <(find "$repo_root/tests/integration" -maxdepth 1 -type f -name '*.sh' -print0 2>/dev/null | sort -z)
integration_selected=0
for test_script in "${integration_tests[@]}"; do
    selected integration "$(basename "$test_script" .sh)" && integration_selected=1
done
if [[ $integration_selected -eq 0 ]]; then
    :
elif [[ ${#integration_tests[@]} -eq 0 ]]; then
    printf 'SKIP integration tests: none found\n'
elif ! command -v qs >/dev/null 2>&1; then
    report_missing "integration tests" "qs" "package quickshell"
else
    for test_script in "${integration_tests[@]}"; do
        selected integration "$(basename "$test_script" .sh)" || continue
        run_check "integration ${test_script#"$repo_root"/}" bash "$test_script"
    done
fi

# --- Runtime -------------------------------------------------------------------------

if [[ -n "$runtime_seconds" ]]; then
    run_check "runtime (nested Hyprland, ${runtime_seconds}s, hotplug)" \
        "$repo_root/scripts/run-nested.sh" --check "$runtime_seconds" --hotplug --temp-config
fi

# --- Summary -------------------------------------------------------------------------

if [[ $dry_run -eq 1 ]]; then
    exit 0
fi
printf '\n%d passed, %d failed\n' "$passes" "$failures"
for name in "${failed_names[@]}"; do
    printf '  failed: %s\n' "$name"
done
printf 'Full output: %s\n' "$log_file"
[[ $failures -eq 0 ]]
