# True Sandbox: Modding

Everything modders build on, in one place: the mod API, the base game mods, example mods, and the modding website.

The base game is made of mods that use the same API you do. Read them, learn from them, and suggest changes.

## What Is Here

| Folder | Contents |
| --- | --- |
| `api/` | The mod API as typed Luau definitions |
| `base/` | The base game, built as mods |
| `examples/` | Small working mods to learn from |
| `site/` | The modding website: guides and the full API reference. `site/examples/` holds the API pages' examples with pictures |
| `tests/realm_violations/` | Checks that server-only and client-only code stays on its side |
| `tests/api_surface/`, `tests/docs_code/` | Tests that the API check catches what it should |
| `tools/` | Scripts that check every mod against the API |

## Start Here

Read the modding website. To run it on your computer:

```
cd site
npm install
npm run dev
```

Then open http://localhost:4321.

## The Website Online

The website lives at [truedocs.studioblack.dev](https://truedocs.studioblack.dev), the only place it's published. It's built from what's committed and put on the server by `tools/server/publish_docs.sh` in the engine repository. To build it the way that script does:

```
cd site
SITE_ADDRESS=https://truedocs.studioblack.dev npm run build
```

## Check Your Changes

```
LUAU_ANALYZE=/path/to/luau-analyze tools/check_api.sh
```

This checks every example mod and every code block on the website in strict mode for each realm, makes sure realm mistakes are caught, and compares the API with `api/surface.lock`, so nothing a mod uses is removed or changed by accident. It prints `All API checks passed` when everything is fine. It needs Python 3.10 or newer; building the analyzer is described in `tools/README.md`.

## Branches and Versions

| Branch | Holds |
| --- | --- |
| `main` | What players have now |
| `dev` | The next update. Changes go here first |

API versions are tagged `v0.1.1`, `v0.2.0`, and so on. Every change is in `CHANGELOG.md`.

## Rules

- Write for people: clear names, short sentences, one example per idea.
- Every API change updates the definitions in `api/`, its page on the website, an example, and the changelog together.
- An example on an API page that shows something is a small mod in `site/examples/<page>/<name>/`, shown with `<Example name="<page>/<name>" />`, and its picture is made by the game from that code. `tools/doc_pictures.sh check` says when a picture is missing or older than its code. See "Pictures on the API Pages" in the engine repository's `docs/TOOLING.md`.
- Every Luau file starts with `--!strict`.
