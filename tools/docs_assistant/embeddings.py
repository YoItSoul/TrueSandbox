"""Search by meaning: each piece, and each question, as a vector from a local embedding model.

The model runs in Ollama beside the chat model (EmbeddingGemma by default). Working out a piece's
vector is the slow part, so vectors are kept in the service's own folder, by a hash of the piece's
text: a publish that changes three pages works out only those pieces again. Questions are compared
with every piece by cosine similarity, which numpy does in a few milliseconds when it's installed.
"""

import hashlib
import json
import math
import urllib.request
from array import array
from pathlib import Path

from search import Index, Piece

BATCH = 32
REQUEST_SECONDS = 300
# EmbeddingGemma was trained with these prompts for search; other models ignore them.
QUESTION_PROMPT = "task: search result | query: "
PIECE_PROMPT = "title: {title} | text: "

try:
    import numpy
except ImportError:
    numpy = None


def text_hash(piece: Piece) -> str:
    return hashlib.sha1(f"{piece.title}\n{piece.text}".encode("utf-8")).hexdigest()


def normalized(vector: list[float]) -> list[float]:
    length = math.sqrt(sum(value * value for value in vector)) or 1.0
    return [value / length for value in vector]


class Embedder:
    def __init__(self, ollama: str, model: str):
        self.address = f"{ollama}/api/embed"
        self.model = model

    def vectors(self, texts: list[str]) -> list[list[float]]:
        body = json.dumps({"model": self.model, "input": texts}).encode("utf-8")
        request = urllib.request.Request(self.address, body, {"Content-Type": "application/json"})
        with urllib.request.urlopen(request, timeout=REQUEST_SECONDS) as response:
            return [normalized(vector) for vector in json.load(response)["embeddings"]]


class KeptVectors:
    """Vectors already worked out, by text hash, in one file of hashes and one of floats."""

    def __init__(self, folder: Path, model: str):
        name = hashlib.sha1(model.encode("utf-8")).hexdigest()[:12]
        self.hashes_file = folder / f"vectors_{name}.json"
        self.floats_file = folder / f"vectors_{name}.bin"
        self.by_hash: dict[str, list[float]] = {}
        if self.hashes_file.exists() and self.floats_file.exists():
            self.read()

    def read(self):
        hashes = json.loads(self.hashes_file.read_text(encoding="utf-8"))
        floats = array("f")
        floats.frombytes(self.floats_file.read_bytes())
        size = len(floats) // max(1, len(hashes))
        for at, hashed in enumerate(hashes):
            self.by_hash[hashed] = list(floats[at * size : (at + 1) * size])

    def write(self, keep: list[str]):
        floats = array("f")
        for hashed in keep:
            floats.extend(self.by_hash[hashed])
        self.floats_file.write_bytes(floats.tobytes())
        self.hashes_file.write_text(json.dumps(keep), encoding="utf-8")


class MeaningIndex:
    def __init__(self, index: Index, embedder: Embedder, folder: Path, log=print):
        self.embedder = embedder
        kept = KeptVectors(folder, embedder.model)
        hashes = [text_hash(piece) for piece in index.pieces]
        missing = [at for at, hashed in enumerate(hashes) if hashed not in kept.by_hash]
        if missing:
            log(f"Working out {len(missing)} of {len(hashes)} pieces' vectors")
        for start in range(0, len(missing), BATCH):
            places = missing[start : start + BATCH]
            texts = [PIECE_PROMPT.format(title=index.pieces[at].title) + index.pieces[at].text for at in places]
            for at, vector in zip(places, embedder.vectors(texts)):
                kept.by_hash[hashes[at]] = vector
        if missing:
            kept.write(hashes)
        rows = [kept.by_hash[hashed] for hashed in hashes]
        self.matrix = numpy.array(rows, dtype=numpy.float32) if numpy is not None else rows

    def closest(self, question: str, most: int) -> list[int]:
        asked = self.embedder.vectors([QUESTION_PROMPT + question])[0]
        if numpy is not None:
            scores = self.matrix @ numpy.array(asked, dtype=numpy.float32)
            return [int(at) for at in numpy.argsort(-scores)[:most]]
        scores = [sum(a * b for a, b in zip(row, asked)) for row in self.matrix]
        return sorted(range(len(scores)), key=scores.__getitem__, reverse=True)[:most]
