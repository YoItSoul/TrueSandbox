#!/usr/bin/env bash
set -euo pipefail

# The pictures on the API pages, made from the examples next to them. Each example is a small mod
# in site/examples/<page>/<name>/ that the page shows with <Example name="<page>/<name>" />. Its
# picture is site/src/assets/api/<page>/<name>.webp, made by the engine repository's
# tools/docs_screenshots.sh, and <name>.json beside it holds the SHA-256 of what it was made from:
# every file of the example and the shared stage (site/examples/stage.json), with Windows line
# endings read as plain ones, so every checkout gives the same hash. A picture that no longer
# matches its code is found here, without the game.
#
#   tools/doc_pictures.sh check          every example has a picture made from its code, used on a page
#   tools/doc_pictures.sh types          every example's code passes luau-analyze in strict mode
#                                        (set LUAU_ANALYZE to it, as for check_api.sh)
#   tools/doc_pictures.sh stale          the examples whose picture is missing or out of date
#   tools/doc_pictures.sh record <name>  notes that <name>'s picture was just made from its code

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
readonly EXAMPLES="$ROOT/site/examples"
readonly STAGE="$EXAMPLES/stage.json"
readonly PICTURES="$ROOT/site/src/assets/api"
readonly PAGES="$ROOT/site/src/content/docs"
readonly REALMS=(shared server client)
SHOWN_EXAMPLES=""

sha256_of_input() {
    if command -v sha256sum > /dev/null; then
        sha256sum | cut -d ' ' -f 1
    else
        shasum -a 256 | cut -d ' ' -f 1
    fi
}

example_hash() {
    (
        cd "$EXAMPLES" || exit 1
        find stage.json "$1" -type f -print0 | LC_ALL=C sort -z | xargs -0 awk '
            FNR == 1 { print "== " FILENAME }
            { sub(/\r$/, ""); print }'
    ) | sha256_of_input
}

example_names() {
    local folder
    for folder in "$EXAMPLES"/*/*/; do
        [[ -f "$folder/mod.toml" ]] || continue
        folder="${folder%/}"
        echo "${folder#"$EXAMPLES"/}"
    done
}

recorded_hash() {
    local record="$PICTURES/$1.json"
    [[ -f "$record" ]] || return 0
    sed -n 's/.*"sha256": *"\([0-9a-f]*\)".*/\1/p' "$record"
}

is_current() {
    local name="$1"
    [[ -f "$PICTURES/$name.webp" && "$(recorded_hash "$name")" == "$(example_hash "$name")" ]]
}

list_stale() {
    local name
    while IFS= read -r name; do
        is_current "$name" || echo "$name"
    done < <(example_names)
}

record() {
    local name="$1"
    [[ -f "$EXAMPLES/$name/mod.toml" ]] || { echo "There's no example called $name." >&2; return 1; }
    [[ -f "$PICTURES/$name.webp" ]] || { echo "$name has no picture to record yet." >&2; return 1; }
    printf '{\n\t"example": "%s",\n\t"sha256": "%s"\n}\n' "$name" "$(example_hash "$name")" > "$PICTURES/$name.json"
}

example_problems() {
    local name="$1" folder="$EXAMPLES/$1"
    local id
    id="$(sed -n 's/^id *= *"\(.*\)".*/\1/p' "$folder/mod.toml")"
    [[ "$id" == "${name#*/}" ]] || echo "$name: the id in mod.toml must be its folder's name, ${name#*/}."
    if [[ -d "$ROOT/base/$id" || -d "$ROOT/examples/$id" ]]; then
        echo "$name: base/ or examples/ already has a mod called $id. Pick another name."
    fi
    if [[ ! -f "$folder/picture.json" ]]; then
        echo "$name: picture.json is missing. It holds the picture's alt text and where the camera stands."
    elif ! grep -q '"alt": *"[^"]' "$folder/picture.json"; then
        echo "$name: picture.json needs an \"alt\" that says what the picture shows."
    fi
    if [[ ! -f "$PICTURES/$name.webp" ]]; then
        echo "$name: there's no picture yet. Make it with tools/docs_screenshots.sh $name in the engine repository."
    elif [[ "$(recorded_hash "$name")" != "$(example_hash "$name")" ]]; then
        echo "$name: the example changed after its picture was made. Make it again with tools/docs_screenshots.sh $name."
    fi
    [[ "$SHOWN_EXAMPLES" == *"<Example name=\"$name\""* ]] || echo "$name: no page shows it. Add <Example name=\"$name\" /> to its page, or delete the example."
}

check() {
    local name picture problems="" seen=""
    [[ -f "$STAGE" ]] || { echo "site/examples/stage.json is missing."; return 1; }
    SHOWN_EXAMPLES="$(grep -rhoE '<Example name="[^"]+"' "$PAGES" || true)"
    while IFS= read -r name; do
        problems+="$(example_problems "$name")"$'\n'
        if [[ " $seen " == *" ${name#*/} "* ]]; then
            problems+="$name: another page has an example called ${name#*/}. Each example's name is its mod id, so it must be unique."$'\n'
        fi
        seen+=" ${name#*/}"
    done < <(example_names)
    for picture in "$PICTURES"/*/*.webp; do
        [[ -f "$picture" ]] || continue
        name="${picture#"$PICTURES"/}"
        name="${name%.webp}"
        [[ -f "$EXAMPLES/$name/mod.toml" ]] || problems+="site/src/assets/api/$name.webp: no example makes it. Delete it with its .json."$'\n'
    done
    problems="$(printf '%s' "$problems" | sed '/^$/d')"
    if [[ -n "$problems" ]]; then
        echo "$problems"
        return 1
    fi
    echo "Every API picture matches its example"
}

type_check() {
    local analyzer="${LUAU_ANALYZE:-luau-analyze}" realm files status=0
    if ! command -v "$analyzer" > /dev/null; then
        echo "luau-analyze not found. Set LUAU_ANALYZE to its path. See docs/TOOLING.md."
        return 1
    fi
    local definitions="${API_DEFINITIONS:-}"
    if [[ -z "$definitions" ]]; then
        definitions="$(mktemp -d)"
        "$ROOT/tools/build_definitions.sh" "$ROOT/api" "$definitions" > /dev/null
    fi
    for realm in "${REALMS[@]}"; do
        mapfile -t files < <(find "$EXAMPLES" -path "*/$realm/*.luau" | LC_ALL=C sort)
        [[ ${#files[@]} -gt 0 ]] || continue
        "$analyzer" --mode=strict "--definitions=$definitions/$realm.d.luau" "${files[@]}" || status=1
    done
    [[ -n "${API_DEFINITIONS:-}" ]] || rm -rf "$definitions"
    [[ "$status" -eq 0 ]] && echo "Every example's code passes the type check"
    return "$status"
}

main() {
    case "${1:-check}" in
        check) check ;;
        types) type_check ;;
        stale) list_stale ;;
        record)
            [[ $# -eq 2 ]] || { echo "Usage: tools/doc_pictures.sh record <page>/<name>" >&2; return 1; }
            record "$2"
            ;;
        *)
            echo "Usage: tools/doc_pictures.sh check | types | stale | record <page>/<name>" >&2
            return 1
            ;;
    esac
}

main "$@"
