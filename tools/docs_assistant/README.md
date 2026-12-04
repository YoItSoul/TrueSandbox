# Docs Assistant

The chat on every page of truedocs.studioblack.dev (`site/src/scripts/assistant.ts`, opened from the corner or the "Ask the docs" page) sends questions here. It shows the pages that cover a question at once, then what the assistant is doing, then the checked answer, and keeps the conversation in the browser across pages. A local Gemma 4 model answers them from the docs, on the same machine as the site, so nothing is paid for and no question leaves the machine.

An answer must never say something false about the API, so none of it is shown until it's checked: every API name it mentions has to exist, and every code block has to pass the type checker. When one fails, the model is given what failed, the closest real names, the pages about them, and their exact declarations, and writes the answer again, up to twice. If only its code still fails, the visitor gets its words, which passed the name check, without any of its code. If its words fail too, the visitor gets no answer, only the pages that cover the question.

| File | What it does |
| --- | --- |
| `server.py` | The service: takes a question at `/assistant/ask`, finds what answers it, has the model answer, and shows the answer only once it's checked |
| `server.py` `/assistant/search?q=` | The best pieces for what's typed in search, by words and meaning without the model, shown above Pagefind's word matches when the search reads like a question |
| `jobs.py` | Keeps each question's progress and answer for 10 minutes, so a page opened mid-answer picks it up again from `/assistant/result/<id>` |
| `search.py` | Finds the pieces that answer a question, by words (BM25) and by meaning, and joins the two rankings |
| `embeddings.py` | Search by meaning: each piece's vector from a local embedding model, kept between runs |
| `checking.py` | Type-checks each Luau block in an answer with `luau-analyze`, in its realm |
| `options.py` | Checks the keys of every options table in an answer's code against its type's fields, which `luau-analyze` lets through |
| `luau_text.py` | Reads Luau without running it: code with its strings and comments set aside, and each table type's whole set of fields, through the types it's joined to with `&` |
| `reference.py` | The exact declarations of the API names a piece of text uses, and the fields of the option types they take, for the model to write against |
| `verify.py` | Checks every API name an answer mentions, in its words and code, against `api_known.json`, and finds the closest real names for any that don't exist |
| `test_checks.py` | Tests for those checks, from mistakes real answers made: `LUAU_ANALYZE=<luau-analyze> python -m unittest discover tools/docs_assistant`, after building the site |
| `truedocs-assistant.service` | The systemd unit that runs it |
| `nginx.conf` | The part of the site's nginx config that passes `/assistant/` to it, with the per-address limits: strict on questions, gentler on `/assistant/result/` |

What it knows comes from the site's build: `site/src/assistant-index.mjs` writes `dist/assistant/index.json` (every docs section, the API's definition files, the examples, and the Base mods' code and READMEs) and the three realms' definitions beside it. It also writes `api_names.txt`, every global's functions and events by name (its globals go in front of every question), `api_known.json`, every name a mod can use, which answers are checked against, and `api_declarations.json` and `api_shapes.json`, every function's declaration and every table type's fields. All of them come from the API's definitions and the Luau libraries' docs pages, so nothing is kept up to date by hand. Publishing the site publishes those too, and the service reads the index again when it changes. Vectors are worked out again only for pieces whose text changed.

The service needs Python 3.10 or newer and nothing else; with numpy installed, search by meaning is faster. Ollama runs the models, listening on 127.0.0.1 only, with `OLLAMA_MAX_LOADED_MODELS=2` so the chat model and the embedding model stay loaded together: each question is embedded too, and with room for one model Ollama would swap them on every question.

## Settings

All are environment variables, set in the unit:

| Variable | Default | What it is |
| --- | --- | --- |
| `ASSISTANT_MODEL` | `gemma4:e4b` | The Ollama model that answers. On the docs machine's CPU it reads a 6,000-token question in about 11 s and writes 36 tokens a second; the 12b and 26b-a4b models were 3 to 4 times slower, and 26b-a4b pushed the game servers into swap |
| `ASSISTANT_EMBEDDING_MODEL` | `embeddinggemma:300m` | The Ollama model for search by meaning: about 6 minutes for every piece the first time, then only changed ones. Without it, search is by words only, and it tries again every 5 minutes |
| `ASSISTANT_DATA` | `/opt/TrueSandboxServer/docs/assistant` | Where the site's build put `index.json` and the definitions |
| `ASSISTANT_KEEP` | `/var/lib/truedocs-assistant` | Where it keeps the pieces' vectors |
| `LUAU_ANALYZE` | `/opt/TrueSandboxServer/luau-analyze` | The type checker, built as `tools/build_analyzer.sh` does in the engine. Without it, code isn't checked |
| `ASSISTANT_COOLDOWN_SECONDS` | `20` | How long one address waits between questions |
| `ASSISTANT_MOST_WAITING` | `6` | How many questions can wait behind the one being answered |
| `ASSISTANT_CONTEXT_CHARACTERS` | `9000` | How much of the docs goes with each question. The model reads about 545 tokens a second on the docs machine, and code is dense, so each 1,000 characters costs about half a second before the answer starts. The log says how many tokens each question read |
| `ASSISTANT_ANSWER_TOKENS` | `1400` | The longest answer |
| `ASSISTANT_WINDOW_TOKENS` | `12288` | The model's context window |
| `ASSISTANT_THINK` | `false` | Whether Gemma thinks before it answers. Thinking writes several hundred tokens nobody sees first, so on the docs machine it put the first words 10 to 35 s later; without it they start about 6 s after a question |
| `ASSISTANT_PORT` | `8787` | The port on 127.0.0.1 nginx passes to |
| `OLLAMA_URL` | `http://127.0.0.1:11434` | Where Ollama listens |

## Trying it on your own machine

With Ollama running and the site built:

```
ASSISTANT_DATA=site/dist/assistant ASSISTANT_KEEP=/tmp/assistant LUAU_ANALYZE=<luau-analyze> python tools/docs_assistant/server.py
curl -N -X POST http://127.0.0.1:8787/assistant/ask -H 'Content-Type: application/json' -d '{"question": "How do I spawn a crate every 10 seconds?"}'
```
