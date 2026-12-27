"""Validate Spanish story and radio episodes."""

import argparse
import json
import sys
import unicodedata
from pathlib import Path

DEFAULT_PATH = Path(__file__).resolve().parents[2] / "assets/library/es.json"
TYPES = ("story", "radio")


def _nonblank(value):
    return isinstance(value, str) and bool(value.strip())


def _strings(obj, path, *fields):
    return [
        f"{path}.{field}: expected a nonblank string"
        for field in fields
        if not _nonblank(obj.get(field))
    ]


def _unique(key, path, seen, errors):
    if key in seen:
        errors.append(f"{path}: duplicate of {seen[key]}")
    else:
        seen[key] = path


def _question(question, path):
    if not isinstance(question, dict):
        return [f"{path}: expected an object"]
    errors = _strings(question, path, "prompt", "explanation")
    choices = question.get("choices")
    if not isinstance(choices, list) or len(choices) != 3:
        errors.append(f"{path}.choices: expected an array of three choices")
    else:
        seen = {}
        for i, choice in enumerate(choices):
            here = f"{path}.choices[{i}]"
            if not _nonblank(choice):
                errors.append(f"{here}: expected a nonblank string")
                continue
            key = unicodedata.normalize("NFC", " ".join(choice.split()).casefold())
            _unique(key, here, seen, errors)
    answer = question.get("answer")
    if type(answer) is not int or not 0 <= answer < 3:
        errors.append(f"{path}.answer: expected an integer from 0 to 2")
    return errors


def _lines(lines, path):
    if not isinstance(lines, list):
        return [f"{path}: expected an array"]
    errors = []
    useful = questions = 0
    for i, line in enumerate(lines):
        here = f"{path}[{i}]"
        if not isinstance(line, dict):
            errors.append(f"{here}: expected an object")
            continue
        issues = _strings(line, here, "speaker", "text", "translation")
        errors.extend(issues)
        if not issues:
            useful += 1
        if "question" in line:
            issues = _question(line["question"], f"{here}.question")
            errors.extend(issues)
            if not issues:
                questions += 1
    if useful < 4:
        errors.append(f"{path}: expected at least 4 complete lines, found {useful}")
    if questions < 2:
        errors.append(f"{path}: expected at least 2 valid questions, found {questions}")
    return errors


def validate(data) -> list[str]:
    """Return path-specific errors, or an empty list for a valid library."""
    if not isinstance(data, dict):
        return ["$: expected an object"]
    episodes = data.get("episodes")
    if not isinstance(episodes, list):
        return ["episodes: expected an array"]
    errors = []
    ids = {}
    types = set()
    for i, episode in enumerate(episodes):
        path = f"episodes[{i}]"
        if not isinstance(episode, dict):
            errors.append(f"{path}: expected an object")
            continue
        errors.extend(_strings(episode, path, "id", "title", "subtitle"))
        identifier = episode.get("id")
        if _nonblank(identifier):
            _unique(identifier, f"{path}.id", ids, errors)
        kind = episode.get("type")
        if kind in TYPES:
            types.add(kind)
        else:
            errors.append(f"{path}.type: expected story or radio")
        if episode.get("level") not in ("A1", "A2", "B1"):
            errors.append(f"{path}.level: expected A1, A2 or B1")
        errors.extend(_lines(episode.get("lines"), f"{path}.lines"))
    for kind in TYPES:
        if kind not in types:
            errors.append(f"episodes: missing {kind} episode")
    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path", nargs="?", type=Path, default=DEFAULT_PATH)
    path = parser.parse_args().path
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        print(f"{path}: {exc}", file=sys.stderr)
        return 1
    errors = validate(data)
    if errors:
        for error in errors:
            print(f"{path}: {error}", file=sys.stderr)
        return 1
    print(f"{path}: {len(data['episodes'])} valid episodes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
