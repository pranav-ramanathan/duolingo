"""Check the Spanish lessons and conversations without starting Flutter."""

import argparse
from collections import Counter
import json
from pathlib import Path
import re
import unicodedata


ASSETS = Path(__file__).resolve().parents[2] / "assets"

# Numbers are character budgets for 360dp review samples, never pass/fail limits.
WORD_HINTS = object()
ITEM = {"target": 48, "english": 48, "tip": 120, "alternatives": [48], "wordHints": WORD_HINTS}
OPTIONAL = {"alternatives", "wordHints"}
LESSON = {"title": 30, "items": [ITEM]}
UNIT = {"title": 30, "guide": 240, "lessons": [LESSON]}
TURN = {"prompt": 60, "translation": 60, "replies": [48], "hint": 90, "tip": 120}
SCENE = {"title": 30, "goal": 90, "turns": [TURN]}
COURSE = {"code": "es", "locale": "es-ES", "name": "Spanish", "units": [UNIT]}
CONTENT = (
    ("course/es.json", COURSE, ("units", "lessons", "items", "alternatives")),
    ("conversations/es.json", {"scenes": [SCENE]}, ("scenes", "turns", "replies")),
)

# "Todo" is an ordinary Spanish word. Match the standalone task marker only.
PLACEHOLDER = re.compile(
    r"^TODO(?:$|\s*:)|\b(?:FIXME|TBD)\b|(?i:\blorem ipsum\b|^placeholder$)"
    r"|\{\{[^{}]+\}\}|\$\{[^{}]+\}|\{[a-zA-Z_0-9]+\}"
    r"|(?i:\[(?:todo|fixme|tbd|placeholder)\])|%[sd]\b|^_{3,}$"
)
FOLD = str.maketrans({
    "á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ü": "u",
    "‘": "'", "’": "'", "ʼ": "'", "＇": "'", "‐": "-", "‑": "-",
})

# An order can name a drink, a modifier ("without sugar") or both.
EN_ORDER = re.compile(
    r"(?:(?:a |the )?(coffee|tea|milk|water)\b ?)?(?:(with|without) (milk|sugar))?"
)
ES_ORDER = re.compile(
    r"(?:(?:un |una |el |la )?(cafe|te|leche|agua)\b ?)?(?:(con|sin) (leche|azucar))?"
)
ORDER_TERMS = {
    "coffee": "cafe", "tea": "te", "milk": "leche", "water": "agua",
    "with": "con", "without": "sin", "sugar": "azucar",
}
NUMERALS = {
    word: str(n) for n, word in enumerate(
        "cero uno dos tres cuatro cinco seis siete ocho nueve diez once doce".split()
    )
}


def json_object(pairs):
    obj = {}
    for key, value in pairs:
        if key in obj:
            raise ValueError(f"duplicate key {key!r}")
        obj[key] = value
    return obj


def has_text(value):
    return isinstance(value, str) and any(c.isprintable() and not c.isspace() for c in value)


def answer_keys(text, spoken):
    """Lessons accept two elision spellings. Dialogue treats punctuation as a space."""
    folded = unicodedata.normalize("NFC", text.casefold())
    words = re.findall(r"[^\W_]+(?:['-][^\W_]+)*", folded.translate(FOLD))
    phrase = " ".join(words)
    if spoken:
        phrase = phrase.replace("-", " ").replace("'", " ").replace("ñ", "n")
    return phrase.replace("'", ""), phrase.replace("'", " ")


def conflicting_orders(english, spanish):
    """Require explicit conflicting terms on both sides of a complete order."""
    order = EN_ORDER.fullmatch(english.removeprefix("please ").removesuffix(" please"))
    reply = ES_ORDER.fullmatch(spanish.removeprefix("por favor ").removesuffix(" por favor"))
    if not order or not reply:
        return False
    return any(
        en and es and ORDER_TERMS[en] != es
        for en, es in zip(order.groups(), reply.groups())
    )


def contradicts(original, variant):
    """Only flag a direct reversal in otherwise identical Spanish phrases."""
    original = original.removeprefix("yo ")
    variant = variant.removeprefix("yo ")
    if original == "no " + variant or variant == "no " + original:
        return True
    left, right = original.split(), variant.split()
    if len(left) != len(right):
        return False
    changes = [(a, b) for a, b in zip(left, right) if a != b]
    if len(changes) != 1:
        return False
    a, b = changes[0]
    if {a, b} in ({"con", "sin"}, {"izquierda", "derecha"}, {"si", "no"}):
        return True
    a, b = NUMERALS.get(a, a), NUMERALS.get(b, b)
    return a.isdecimal() and b.isdecimal() and a.lstrip("0") != b.lstrip("0")


class Report:
    def __init__(self):
        self.counts = Counter()
        self.errors = []
        self.warnings = []

    def translation(self, path, english, spanish, original=None):
        if not has_text(english) or not has_text(spanish):
            return
        en = answer_keys(english, False)[1]
        es = answer_keys(spanish, False)[1]
        if not en or not es:
            return  # Word checks identify the offending field.
        if en == es:
            self.errors.append(f"{path}: copied text instead of a translation")
        elif conflicting_orders(en, es):
            self.errors.append(f"{path}: conflicting orders in {english!r} / {spanish!r}")
        elif has_text(original) and contradicts(answer_keys(original, False)[1], es):
            self.errors.append(f"{path}: {spanish!r} contradicts {original!r}")

    def unique(self, group, entries, minimum=0, variants=(), *, spoken=False):
        """A variant participates in collisions but cannot supply a distractor."""
        owners = {}
        distinct = 0
        for index, (path, text) in enumerate([*entries, *variants]):
            if not has_text(text):
                continue  # The schema already reports missing and malformed fields.
            key, spaced = answer_keys(text, spoken)
            if not key:
                self.errors.append(f"{path}: expected a word or number")
                continue
            previous = owners.get(key) or owners.get(spaced)
            if previous:
                self.errors.append(f"{path}: duplicate or ambiguous with {previous}")
            elif index < len(entries):
                distinct += 1
            owners.setdefault(key, path)
            owners.setdefault(spaced, path)
        if distinct < minimum:
            self.errors.append(f"{group}: need {minimum} distinct choices, got {distinct}")

    def check_choices(self, field, path, rows):
        if field == "replies":
            self.unique(path, rows, 2, spoken=True)
        elif field == "scenes":
            titles = [(f"{p}.title", row.get("title")) for p, row in rows if isinstance(row, dict)]
            self.unique(path, titles)
        elif field == "turns":
            for p, row in rows:
                if isinstance(row, dict):
                    self.translation(f"{p}.translation", row.get("translation"), row.get("prompt"))
        elif field == "items":
            items = [(p, row) for p, row in rows if isinstance(row, dict)]
            english = [(f"{p}.english", row.get("english")) for p, row in items]
            targets = [(f"{p}.target", row.get("target")) for p, row in items]
            variants = []
            for p, row in items:
                self.translation(f"{p}.english", row.get("english"), row.get("target"))
                if isinstance(row.get("alternatives"), list):
                    for i, alt in enumerate(row["alternatives"]):
                        location = f"{p}.alternatives[{i}]"
                        variants.append((location, alt))
                        self.translation(location, row.get("english"), alt, row.get("target"))
            self.unique(f"{path} (english)", english, 3)
            self.unique(f"{path} (target)", targets, 3, variants)

    def check(self, data, schema, path="$"):
        if schema is WORD_HINTS:
            if not isinstance(data, dict):
                self.errors.append(f"{path}: expected a map of Spanish words to English hints")
                return
            for word, hint in data.items():
                if not has_text(word):
                    self.errors.append(f"{path}: expected a nonblank Spanish word or expression")
                self.check(hint, 48, f"{path}[{word!r}]")
        elif isinstance(schema, dict):
            if not isinstance(data, dict):
                self.errors.append(f"{path}: expected an object")
                return
            for field in sorted(data.keys() - schema.keys()):
                self.errors.append(f"{path}.{field}: unexpected field")
            for field, child in schema.items():
                if field in data:
                    self.check(data[field], child, f"{path}.{field}")
                elif field not in OPTIONAL:
                    self.errors.append(f"{path}.{field}: missing field")
        elif isinstance(schema, list):
            field = path.rsplit(".", 1)[1]
            if not isinstance(data, list) or (not data and field != "alternatives"):
                expected = "a list" if field == "alternatives" else "a nonempty list"
                self.errors.append(f"{path}: expected {expected}")
                return
            self.counts[field] += len(data)
            rows = [(f"{path}[{i}]", row) for i, row in enumerate(data)]
            for location, row in rows:
                self.check(row, schema[0], location)
            self.check_choices(field, path, rows)
        elif isinstance(schema, str):
            if data != schema:
                self.errors.append(f"{path}: expected {schema!r}, got {data!r}")
        elif not has_text(data):
            self.errors.append(f"{path}: expected a nonblank string")
        elif PLACEHOLDER.search(data.strip()):
            self.errors.append(f"{path}: unresolved placeholder")
        elif path.endswith((".prompt", ".translation")) and not answer_keys(data, False)[0]:
            self.errors.append(f"{path}: expected a word or number")
        elif len(data.strip()) > schema:
            preview = " ".join(data.split())
            if len(preview) > 80:
                preview = preview[:79] + "…"
            self.warnings.append(f"{path} ({len(data.strip())} chars, budget {schema}) {preview!r}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--assets", type=Path, default=ASSETS,
                        help="directory containing course/ and conversations/")
    args = parser.parse_args()
    errors = []
    samples = []
    warnings = 0
    for name, schema, fields in CONTENT:
        path = args.assets / name
        report = Report()
        try:
            for other in sorted(path.parent.rglob("*.json", case_sensitive=False)):
                if other != path:
                    errors.append(f"{other.relative_to(args.assets)}: only {name} is allowed")
            text = path.read_text(encoding="utf-8")
            report.check(json.loads(text, object_pairs_hook=json_object), schema)
        except (OSError, ValueError) as error:
            errors.append(f"{name}: {error}")
            continue
        print(name, *(f"{key}={report.counts[key]}" for key in fields))
        errors.extend(f"{name} {error}" for error in report.errors)
        warnings += len(report.warnings)
        samples.extend(f"{name} {warning}" for warning in report.warnings[:2])
    print(f"\nErrors ({len(errors)})")
    for error in errors:
        print(" ", error)
    print(f"\n360dp length warnings ({warnings}, up to two samples per file)")
    for sample in samples:
        print(" ", sample)
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
