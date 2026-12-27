import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import episodes


def episode(kind, level, number=1, count=4):
    lines = []
    for i in range(count):
        line = {"speaker": "Ana", "text": f"Frase {i}", "translation": f"Line {i}"}
        if i % 2 == 0:
            line["question"] = {
                "prompt": "¿Qué dijo Ana?",
                "choices": ["El café", "Sí", "Si"],
                "answer": i % 3,
                "explanation": "Escucha a Ana.",
            }
        lines.append(line)
    return {
        "id": f"{kind}-{number:02}", "type": kind, "level": level,
        "title": "Una tarde", "subtitle": "En Madrid", "lines": lines,
    }


class EpisodeTests(unittest.TestCase):
    def setUp(self):
        self.story = episode("story", "A1")
        self.data = {"episodes": [self.story, episode("radio", "A2")]}
        self.line = self.story["lines"][0]
        self.question = self.line["question"]

    def assertIssue(self, path, detail=""):
        errors = episodes.validate(self.data)
        matches = [e for e in errors if e.startswith(path + ":") and detail in e]
        self.assertTrue(matches, errors)

    def test_minimum_and_larger_libraries(self):
        self.assertEqual(episodes.validate(self.data), [])
        self.data["episodes"].append(episode("story", "B1", 2, 7))
        self.assertEqual(episodes.validate(self.data), [])

    def test_structure(self):
        for value in (None, [], {}, {"episodes": {}}, {"episodes": []}):
            self.assertTrue(episodes.validate(value))
        self.data["episodes"].append(None)
        self.assertIssue("episodes[2]")
        self.story["lines"][0] = []
        self.assertIssue("episodes[0].lines[0]")

    def test_types_and_ids(self):
        items = self.data["episodes"]
        items[1]["id"] = self.story["id"]
        self.assertIssue("episodes[1].id", "episodes[0].id")
        for kind in ("story", "radio"):
            self.data["episodes"] = [e for e in items if e["type"] != kind]
            self.assertIssue("episodes", kind)

    def test_required_fields(self):
        ep = "episodes[0]"
        line = ep + ".lines[0]"
        q = line + ".question"
        for obj, path, fields, invalid in [
            (self.story, ep, ("id", "title", "subtitle"), [" \t", 1, []]),
            (self.story, ep, ("level",), ["B2", {}]),
            (self.story, ep, ("type",), ["podcast", []]),
            (self.story, ep, ("lines",), ["text", {}]),
            (self.line, line, ("speaker", "text", "translation"), [" ", 2]),
            (self.question, q, ("prompt", "explanation"), ["\n", False]),
            (self.question, q, ("choices",), ["abc", [], ["a", "b"], list("abcd")]),
            (self.question, q, ("answer",), [-1, 3, 1.0, True, False, "1"]),
        ]:
            for field in fields:
                original = obj.pop(field)
                self.assertIssue(f"{path}.{field}")
                for value in [None, *invalid]:
                    with self.subTest(field=field, value=value):
                        obj[field] = value
                        self.assertIssue(f"{path}.{field}")
                obj[field] = original

    def test_choices(self):
        for value in [" \t", 3, [], "El café", "  EL\t CAFE\u0301 "]:
            self.question["choices"][2] = value
            self.assertIssue("episodes[0].lines[0].question.choices[2]")

    def test_complete_lines_per_episode(self):
        lines = self.story["lines"]
        lines.pop()
        self.assertIssue("episodes[0].lines", "at least 4")
        lines.append({"speaker": "Ana", "text": " ", "translation": "Hello"})
        self.assertIssue("episodes[0].lines", "at least 4")

    def test_valid_questions_per_episode(self):
        del self.line["question"]
        self.assertIssue("episodes[0].lines", "at least 2")
        self.line["question"] = None
        self.assertIssue("episodes[0].lines[0].question")
        self.assertIssue("episodes[0].lines", "at least 2")

    def test_cli(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            script = root / "verification/content/episodes.py"
            script.parent.mkdir(parents=True)
            shutil.copyfile(episodes.__file__, script)
            asset = root / "assets/library/es.json"
            asset.parent.mkdir(parents=True)
            content = json.dumps(self.data, ensure_ascii=False)
            asset.write_text(content, encoding="utf-8")

            def run(*args):
                return subprocess.run(
                    [sys.executable, script, *args], cwd=root,
                    capture_output=True, text=True,
                )

            result = run()
            self.assertEqual(result.returncode, 0, result.stderr)
            other = root / "other.json"
            cases = [(None, "other.json"), ("{", "line 1"), ("{}", "episodes")]
            for content, message in cases:
                if content is not None:
                    other.write_text(content, encoding="utf-8")
                result = run(other)
                self.assertEqual(result.returncode, 1)
                self.assertIn(message, result.stderr)
                self.assertNotIn("Traceback", result.stderr)


if __name__ == "__main__":
    unittest.main()
