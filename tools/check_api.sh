#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
readonly ANALYZER="${LUAU_ANALYZE:-luau-analyze}"
# Each run builds the definitions in a folder of its own, so two checks run at once (two
# sessions, or a check while the docs build) never read each other's half-written files.
DIST_DIR="$(mktemp -d)"
readonly DIST_DIR
trap 'rm -rf "$DIST_DIR"' EXIT
readonly REALMS=(shared server client tests)
readonly SURFACE_LOCK="$ROOT/api/surface.lock"
readonly VIOLATIONS_DIR="$ROOT/tests/realm_violations"
PYTHON=""

definition_argument() {
    local realm="$1"
    echo "--definitions=$DIST_DIR/$realm.d.luau"
}

luau_files_in() {
    find "$1" -name '*.luau' | sort
}

analyze_folder() {
    local realm="$1"
    local folder="$2"
    local files

    [[ -d "$folder" ]] || return 0
    mapfile -t files < <(luau_files_in "$folder")
    [[ ${#files[@]} -gt 0 ]] || return 0

    "$ANALYZER" --mode=strict "$(definition_argument "$realm")" "${files[@]}"
}

check_mod() {
    local mod_dir="$1"
    local realm
    local status=0

    for realm in "${REALMS[@]}"; do
        analyze_folder "$realm" "$mod_dir/$realm" || status=1
    done
    return "$status"
}

check_examples() {
    local mod_dir
    local status=0

    for mod_dir in "$ROOT"/examples/*/ "$ROOT"/base/*/ "$ROOT"/site/examples/*/*/; do
        echo "Checking $(basename "$mod_dir")"
        check_mod "$mod_dir" || status=1
    done
    return "$status"
}

# Gameplay keeps the game's clock: Timers.now(), and Timers on the
# server. os.clock() is the computer's own clock and Events.Update comes
# with each frame, so a server that goes by them lets the frame rate, or
# a slow computer, change what happens.
# A line that isn't gameplay (timing your own code, say) says why after
# this mark. Comments are skipped: what follows "--" isn't looked at.
readonly NOT_GAMEPLAY="-- not gameplay:"

existing_folders() {
    local folder

    for folder in "$@"; do
        if [[ -d "$folder" ]]; then
            echo "$folder"
        fi
    done
}

# The unmarked lines in the folders' scripts that match `pattern` (an
# awk pattern, without backslashes, which awk -v would eat) before any
# comment, as "file:line: text".
unmarked_uses() {
    local pattern="$1"
    shift

    [[ $# -gt 0 ]] || return 0
    find "$@" -name '*.luau' -print0 | xargs -0 awk -v pattern="$pattern" -v mark="$NOT_GAMEPLAY" '
        {
            code = $0
            comment = index(code, "--")
            if (comment > 0) code = substr(code, 1, comment - 1)
            if (code ~ pattern && index($0, mark) == 0) print FILENAME ":" FNR ": " $0
        }'
}

check_game_time() {
    local mod_dir found
    local server=()
    local shared=()

    echo "Checking that server and shared code keeps game time"
    for mod_dir in "$ROOT"/examples/*/ "$ROOT"/base/*/ "$ROOT"/site/examples/*/*/; do
        server+=("${mod_dir}server")
        shared+=("${mod_dir}shared")
    done
    mapfile -t server < <(existing_folders "${server[@]}")
    mapfile -t shared < <(existing_folders "${shared[@]}")
    found="$(
        unmarked_uses 'os[.]clock[(]' "${server[@]}" "${shared[@]}"
        unmarked_uses 'Events[.]Update([^A-Za-z0-9_]|$)' "${server[@]}"
    )"
    [[ -n "$found" ]] || return 0
    echo "${found//"$ROOT"\//}"
    echo "Time gameplay by the game's clock: Timers.now(), and Timers on the server (see the Timers page). A line that isn't gameplay says why after \"$NOT_GAMEPLAY\"."
    return 1
}

violation_is_caught() {
    local realm="$1"
    local violation_file="$2"
    local expected_text output

    expected_text="$(<"${violation_file%.luau}.expected")"

    if output="$("$ANALYZER" --mode=strict "$(definition_argument "$realm")" "$violation_file" 2>&1)"; then
        echo "NOT CAUGHT: $violation_file produced no errors"
        return 1
    fi

    if [[ "$output" != *"$expected_text"* ]]; then
        echo "WRONG ERROR: $violation_file did not report '$expected_text'"
        echo "$output"
        return 1
    fi
}

expected_file_has_its_test() {
    local expected_file="$1"

    if [[ ! -f "${expected_file%.expected}.luau" ]]; then
        echo "NO TEST: ${expected_file#"$ROOT"/} has no .luau beside it, so it never runs"
        return 1
    fi
}

check_realm_violations() {
    local realm violation_file expected_file
    local status=0

    for realm in "${REALMS[@]}"; do
        [[ -d "$VIOLATIONS_DIR/$realm" ]] || continue
        while IFS= read -r violation_file; do
            echo "Expecting an error from $realm/$(basename "$violation_file")"
            violation_is_caught "$realm" "$violation_file" || status=1
        done < <(luau_files_in "$VIOLATIONS_DIR/$realm")
        for expected_file in "$VIOLATIONS_DIR/$realm"/*.expected; do
            expected_file_has_its_test "$expected_file" || status=1
        done
    done
    return "$status"
}

run_python() {
    "$PYTHON" -B "$@"
}

check_surface() {
    if [[ "${ACCEPT_SURFACE:-}" == "1" || ! -f "$SURFACE_LOCK" ]]; then
        run_python "$ROOT/tools/api_surface.py" save "$DIST_DIR" "$SURFACE_LOCK"
        return 0
    fi
    echo "Checking the API against api/surface.lock"
    run_python "$ROOT/tools/api_surface.py" check "$DIST_DIR" "$SURFACE_LOCK"
}

# Every name follows the rules on the Naming page (start/naming.mdx): camelCase members, PascalCase
# events and types, Seconds on times, getX only beside setX, max and min on limits, and no
# true/false as a plain argument. Names marked deprecated pass.
check_naming() {
    echo "Checking the API's names"
    run_python "$ROOT/tools/api_naming.py" "$ROOT/api" "$SURFACE_LOCK"
}

# Every part of the API gets its own docs page (decision 0060 in the engine repository): the site
# reads each part's realms and signature from site/src/data/api.json, written here from the
# definitions, and every part must be on a page.
write_members() {
    run_python "$ROOT/tools/api_members.py" "$DIST_DIR" "$ROOT/site/src/data/api.json"
}

check_docs_members() {
    echo "Checking that every part of the API has a docs page"
    run_python "$ROOT/tools/docs_members.py" "$ROOT/site/src/data/api.json" "$ROOT/site/src/content/docs"
}

check_docs_code() {
    echo "Type-checking the code on the docs pages"
    run_python "$ROOT/tools/docs_code.py" "$(command -v "$ANALYZER")" "$DIST_DIR" "$ROOT/site/src/content/docs"
}

check_front_matter() {
    echo "Checking that every docs page's front matter reads"
    if ! command -v node > /dev/null; then
        echo "Node.js not found. The front matter check reads it with the site's own parser."
        return 1
    fi
    node "$ROOT/tools/front_matter.mjs" "$ROOT/site"
}

check_option_keys() {
    echo "Checking the keys of options tables in base, the examples, and the docs"
    run_python "$ROOT/tools/option_keys.py" "$DIST_DIR" "$ROOT/site/src/data/api.json"
}

check_the_checks() {
    local test_file
    local status=0

    for test_file in "$ROOT"/tests/*/test_*.py; do
        echo "Testing the check itself: ${test_file#"$ROOT"/}"
        LUAU_ANALYZE="$(command -v "$ANALYZER")" run_python "$test_file" || status=1
    done
    return "$status"
}

require_analyzer() {
    if ! command -v "$ANALYZER" > /dev/null; then
        echo "luau-analyze not found. Set LUAU_ANALYZE to its path. See docs/TOOLING.md."
        exit 1
    fi
}

require_python() {
    local candidate

    for candidate in python3 python; do
        if "$candidate" -c 'import sys; sys.exit(sys.version_info < (3, 10))' > /dev/null 2>&1; then
            PYTHON="$candidate"
            return 0
        fi
    done
    echo "Python 3.10 or newer not found. The surface and docs checks need it. See tools/README.md."
    exit 1
}

main() {
    local status=0

    require_analyzer
    require_python
    "$ROOT/tools/build_definitions.sh" "$ROOT/api" "$DIST_DIR"
    check_examples || status=1
    check_game_time || status=1
    check_realm_violations || status=1
    check_surface || status=1
    check_naming || status=1
    write_members || status=1
    check_docs_members || status=1
    check_docs_code || status=1
    check_front_matter || status=1
    check_option_keys || status=1
    check_the_checks || status=1
    API_DEFINITIONS="$DIST_DIR" "$ROOT/tools/doc_pictures.sh" check || status=1

    if [[ "$status" -eq 0 ]]; then
        echo "All API checks passed"
    else
        echo "API checks failed"
    fi
    return "$status"
}

main "$@"
