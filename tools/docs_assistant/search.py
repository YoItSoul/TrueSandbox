"""Finds the pieces of the docs, the API, and the mods' code that answer a question.

The pieces come from the site's build (site/src/assistant-index.mjs writes assistant/index.json).
Two rankings are joined:

- **Words**, with BM25, the usual word-matching score, where a word that's rare across the pieces
  counts for more than a common one. Names like `Navigation.rebuild` or `setHighlight` are also
  cut into their words, so "rebuild navigation" finds them, and a piece's title counts three
  times, so the page about a thing comes before pages that only mention it.
- **Meaning**, when an embedding model is there (embeddings.py): "a door that opens when a button
  is pressed" finds the Use and Doors pages though they say it in other words.

Each piece gets 1 / (60 + its place) from each ranking, and the sum decides (reciprocal rank
fusion), so neither ranking's own scale matters.
"""

import json
import math
import re
from collections import Counter
from collections.abc import Callable
from dataclasses import dataclass
from pathlib import Path

WORD = re.compile(r"[A-Za-z_][A-Za-z0-9_]*(?:[.:][A-Za-z_][A-Za-z0-9_]*)*|\d+")
CAMEL_PART = re.compile(r"[A-Z]?[a-z0-9]+|[A-Z]+(?![a-z])")
COMMON_WORDS = frozenset(
    "a an and are as at be but by can do does for from how i if in is it its me my of on or so "
    "that the then this to was what when where which while who why will with you your".split()
)
TITLE_WEIGHT = 3
K1, B = 1.2, 0.75
KIND_WEIGHT = {"docs": 1.0, "api": 0.85, "example": 0.95, "base": 0.8}
FUSION_OFFSET = 60
RANKED_EACH_WAY = 60

# Gives back the places of the pieces closest in meaning to a question, best first.
MeaningSearch = Callable[[str, int], list[int]]


def stem(word: str) -> str:
    """"opens", "opened", and "opening" all count as "open"."""
    for ending in ("ing", "ed", "es", "s"):
        if word.endswith(ending) and len(word) - len(ending) >= 3 and not word.endswith("ss"):
            return word[: -len(ending)]
    return word


def words_of(text: str) -> list[str]:
    """Every word, lowercased and stemmed, with names also cut at dots, colons, underscores, and
    capitals."""
    words: list[str] = []
    for name in WORD.findall(text):
        lowered = name.lower()
        parts = [stem(part.lower()) for piece in re.split(r"[.:_]", name) for part in CAMEL_PART.findall(piece)]
        if lowered not in COMMON_WORDS:
            words.append(stem(lowered))
        words.extend(part for part in parts if part != lowered and part not in COMMON_WORDS)
    return words


@dataclass(frozen=True)
class Piece:
    kind: str
    title: str
    url: str
    member: str
    text: str


class Index:
    def __init__(self, pieces: list[Piece]):
        self.pieces = pieces
        self.counts = [Counter(self.words_in(piece)) for piece in pieces]
        self.lengths = [sum(count.values()) for count in self.counts]
        self.average_length = sum(self.lengths) / max(1, len(self.lengths))
        having = Counter(word for count in self.counts for word in count)
        total = len(pieces)
        self.rarity = {word: math.log(1 + (total - many + 0.5) / (many + 0.5)) for word, many in having.items()}

    @staticmethod
    def words_in(piece: Piece) -> list[str]:
        return words_of(piece.text) + words_of(f"{piece.title} {piece.member}") * TITLE_WEIGHT

    def score(self, at: int, asked: list[str]) -> float:
        count, length = self.counts[at], self.lengths[at]
        total = 0.0
        for word in asked:
            seen = count.get(word, 0)
            if seen:
                spread = K1 * (1 - B + B * length / self.average_length)
                total += self.rarity[word] * seen * (K1 + 1) / (seen + spread)
        return total * KIND_WEIGHT.get(self.pieces[at].kind, 1.0)

    def by_words(self, question: str, most: int) -> list[int]:
        asked = list(dict.fromkeys(words_of(question)))
        scored = [(self.score(at, asked), at) for at in range(len(self.pieces))]
        ranked = sorted((pair for pair in scored if pair[0] > 0), reverse=True)
        return [at for _, at in ranked[:most]]

    def best(self, question: str, most: int, by_meaning: MeaningSearch | None = None) -> list[Piece]:
        rankings = [self.by_words(question, RANKED_EACH_WAY)]
        if by_meaning:
            rankings.append(by_meaning(question, RANKED_EACH_WAY))
        fused: Counter[int] = Counter()
        for ranking in rankings:
            for place, at in enumerate(ranking):
                fused[at] += 1 / (FUSION_OFFSET + place)
        return [self.pieces[at] for at, _ in fused.most_common(most)]


def load_index(path: Path) -> Index:
    data = json.loads(path.read_text(encoding="utf-8"))
    return Index([Piece(**piece) for piece in data["pieces"]])


def picked_for(index: Index, question: str, most_characters: int, by_meaning: MeaningSearch | None = None) -> list[Piece]:
    """The best pieces that fit in `most_characters`, at most two from any one page or file."""
    picked: list[Piece] = []
    per_place: Counter[str] = Counter()
    used = 0
    for piece in index.best(question, 40, by_meaning):
        place = piece.url.split("#")[0]
        if per_place[place] >= 2 or used + len(piece.text) > most_characters:
            continue
        picked.append(piece)
        per_place[place] += 1
        used += len(piece.text)
    return picked
