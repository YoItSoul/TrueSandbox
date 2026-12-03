#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
readonly API_DIR="${1:-$ROOT/api}"
readonly DIST_DIR="${2:-$ROOT/dist/api}"
readonly REALMS=(shared server client)
readonly COMMON_SOURCES=(types common)

concatenate_sources() {
    local source

    for source in "$@"; do
        cat "$API_DIR/$source.d.luau"
        printf '\n'
    done
}

mark_comments_for_hover() {
    sed -E 's/^([[:space:]]*)-- /\1--- /'
}

# A line of the shared sources that ends in "-- client" is only on players' games, like
# player.shownName: the client's definitions keep it without the mark, the others leave it out.
# Windows line endings go first, so the mark is found however the files were checked out.
keep_lines_of_realm() {
    local realm="$1"

    if [[ "$realm" == client ]]; then
        tr -d '\r' | sed -E 's/[[:space:]]+-- client$//'
    else
        tr -d '\r' | sed -E '/[[:space:]]-- client$/d'
    fi
}

build_realm_definitions() {
    local realm="$1"

    concatenate_sources "${COMMON_SOURCES[@]}" "$realm" | keep_lines_of_realm "$realm" \
        | mark_comments_for_hover > "$DIST_DIR/$realm.d.luau"
}

# A mod's tests/ files run on the server with Tests besides (api/tests.d.luau), so their definitions
# are the server's and Tests. tests_only.d.luau holds Tests alone, for the surface and the docs
# site, so the server's parts aren't counted twice.
build_test_definitions() {
    concatenate_sources "${COMMON_SOURCES[@]}" server tests | keep_lines_of_realm server \
        | mark_comments_for_hover > "$DIST_DIR/tests.d.luau"
    concatenate_sources tests | keep_lines_of_realm server | mark_comments_for_hover > "$DIST_DIR/tests_only.d.luau"
}

main() {
    local realm

    mkdir -p "$DIST_DIR"
    for realm in "${REALMS[@]}"; do
        build_realm_definitions "$realm"
    done
    build_test_definitions
    echo "Built definitions in $DIST_DIR"
}

main "$@"
