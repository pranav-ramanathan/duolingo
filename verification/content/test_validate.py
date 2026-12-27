"""Check the Spanish bundle and exercise the validator with temporary assets."""

import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest


SCRIPT = Path(__file__).with_name("validate.py").resolve()


class BundleTest(unittest.TestCase):
    def test_bundled_spanish(self):
        result = subprocess.run(
            [sys.executable, "-B", str(SCRIPT)], capture_output=True, text=True,
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("course/es.json", result.stdout)
        self.assertIn("conversations/es.json", result.stdout)

    def test_flutter_lists_only_the_two_spanish_files_for_content(self):
        pubspec = (SCRIPT.parents[2] / "pubspec.yaml").read_text(encoding="utf-8")
        entries = re.findall(
            r"""^\s*-\s*(?:path:\s*)?['"]?(assets/(?:course|conversations)/[^\s'"#]*)""",
            pubspec, re.MULTILINE,
        )
        self.assertCountEqual(entries, ["assets/course/es.json", "assets/conversations/es.json"])


class ContentTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.assets = Path(directory.name)
        self.items = [
            {"target": "¡Todo bien!", "english": "All good!", "tip": "Todo means all.",
             "alternatives": ["Muy bien."]},
            {"target": "Un café", "english": "A coffee", "tip": "Use un."},
            {"target": "El agua", "english": "The water", "tip": "Use el."},
            {"target": "Por favor", "english": "Please", "tip": "Two words."},
        ]
        self.lesson = {"title": "Drinks", "items": self.items}
        self.unit = {"title": "Ordering", "guide": "Ask for a drink.", "lessons": [self.lesson]}
        self.turn = {"prompt": "¿Y tú?", "translation": "And you?",
                     "replies": ["Un té.", "Agua."], "hint": "Order.", "tip": "Use un."}
        self.scene = {"title": "Café", "goal": "Order tea.", "turns": [self.turn]}
        self.files = {
            "course/es.json": {
                "code": "es", "locale": "es-ES", "name": "Spanish", "units": [self.unit],
            },
            "conversations/es.json": {"scenes": [self.scene]},
        }

    def check(self, status=1):
        for name, data in self.files.items():
            path = self.assets / name
            path.parent.mkdir(exist_ok=True, parents=True)
            path.write_bytes(data if isinstance(data, bytes) else json.dumps(data).encode())
        result = subprocess.run(
            [sys.executable, "-B", str(SCRIPT), "--assets", str(self.assets)],
            capture_output=True, text=True,
        )
        output = result.stdout + result.stderr
        self.assertNotIn("Traceback", output)
        self.assertEqual(result.returncode, status, output)
        return output

    def test_counts_and_scope(self):
        self.unit["lessons"].append({"title": "Review", "items": self.items})
        self.items[1]["alternatives"] = []
        self.items[2].update(target="Todo", english="Everything")
        self.items[3].update(target="Todo bien ahora", english="All good now")
        output = self.check(0)
        self.assertIn("course/es.json", output)
        self.assertIn("conversations/es.json", output)
        self.assertIn("units=1 lessons=2 items=8 alternatives=2", output)
        self.assertIn("scenes=1 turns=1 replies=2", output)

    def test_extra_content_is_rejected_even_when_spanish_is_valid(self):
        self.files["course/fr.json"] = self.files["course/es.json"]
        self.files["conversations/it.json"] = self.files["conversations/es.json"]
        self.files["course/archive/other.JSON"] = {}
        output = self.check()
        for name in ("course/fr.json", "conversations/it.json", "course/archive/other.JSON"):
            self.assertIn(name, output)

    def test_missing_and_malformed_files(self):
        del self.files["conversations/es.json"]
        self.files["course/es.json"] = b'{"code":'
        output = self.check()
        self.assertIn("conversations/es.json:", output)
        self.assertIn("course/es.json:", output)

    def test_repeated_keys_and_invalid_encoding(self):
        self.files["course/es.json"] = b'{"code":"es","code":"es"}'
        self.files["conversations/es.json"] = b"\xff"
        output = self.check()
        self.assertIn("duplicate key", output)
        self.assertIn("conversations/es.json:", output)

    def test_language_identity_and_exact_keys(self):
        self.files["course/es.json"].update(code="xx", locale="es-MX", name="Another language")
        del self.unit["guide"]
        self.turn["tips"] = "Typo"
        del self.turn["tip"]
        output = self.check()
        for field in ("code", "locale", "name", "units[0].guide", "turns[0].tips", "turns[0].tip"):
            self.assertIn("." + field, output)

    def test_invalid_root_and_empty_list(self):
        self.files["course/es.json"] = []
        self.files["conversations/es.json"]["scenes"] = []
        output = self.check()
        self.assertIn("course/es.json $:", output)
        self.assertIn(".scenes:", output)

    def test_bad_containers_and_list_members(self):
        self.unit["lessons"].extend([None, {"title": "A", "items": "text"}])
        self.files["conversations/es.json"]["scenes"].append({"turns": {}})
        self.scene["turns"].append(7)
        self.turn.update(prompt=False, replies=["\t", None], hint="\u00a0")
        self.items[0].update(english=5, alternatives=None)
        self.items[1]["alternatives"] = [" ", {}]
        output = self.check()
        for field in ("lessons[1]", "lessons[2].items", "scenes[1].turns", "turns[1]",
                      "prompt", "replies[0]", "replies[1]", "hint", "english",
                      "items[0].alternatives", "alternatives[0]", "alternatives[1]"):
            self.assertIn("." + field, output)

    def test_choice_pool_uses_distinct_primary_answers(self):
        del self.items[2:]
        self.items[0]["alternatives"] += ["Bien", "De acuerdo", "Sí"]
        self.turn["replies"] = ["Un café."]
        output = self.check()
        self.assertIn(".items (english)", output)
        self.assertIn(".items (target)", output)
        self.assertIn(".replies:", output)

    def test_genuine_language_and_review_are_allowed(self):
        self.items[0].update(target="¿TODO LISTO?", english="Ready?",
                             alternatives=["¿Listo?"], tip="Todo el día means all day.")
        self.items[1].update(target="La salsa", english="Salsa")
        self.items[2].update(target="La sal", english="Salt")
        self.items[3].update(target="Salsa", english="Sauce")
        self.turn["replies"] = ["Sí.", "Sí, gracias."]
        self.scene["turns"].append(dict(self.turn, prompt="¿Otra vez?", translation="Again?"))
        self.check(0)

    def test_copying_the_other_language_is_not_a_translation(self):
        self.items[0]["english"] = "TODO BIEN."
        self.items[1]["alternatives"] = ["A COFFEE!"]
        self.turn["translation"] = "Y tu?"
        output = self.check()
        for field in ("items[0].english", "items[1].alternatives[0]", "turns[0].translation"):
            self.assertIn(field, output)

    def test_wrong_meanings_fail_even_if_all_choices_are_distinct(self):
        self.items[1]["english"] = "A tea."
        self.items[2]["alternatives"] = ["La leche."]
        self.items[3].update(target="Sin azúcar.", english="Without sugar.",
                             alternatives=["Con azúcar."])
        self.turn.update(prompt="¿Un café con leche?", translation="A coffee without milk?")
        output = self.check()
        for field in ("items[1].english", "items[2].alternatives[0]",
                      "items[3].alternatives[0]", "turns[0].translation"):
            self.assertIn(field, output)

    def test_accepted_variants_keep_negation_quantity_and_direction(self):
        self.items[0].update(target="No como carne.", english="I don't eat meat.",
                             alternatives=["Yo como carne."])
        self.items[1].update(target="Dos cafés.", english="Two coffees.",
                             alternatives=["Tres cafés."])
        self.items[2].update(target="Gira a la izquierda.", english="Turn left.",
                             alternatives=["Gira a la derecha."])
        self.items[3].update(target="Una mesa con vistas.", english="A table with a view.",
                             alternatives=["Una mesa sin vistas."])
        output = self.check()
        for index in range(len(self.items)):
            self.assertIn(f"items[{index}].alternatives[0]", output)

    def test_digits_can_express_the_same_quantity(self):
        self.items[1].update(target="Dos cafés.", english="Two coffees.",
                             alternatives=["2 cafés."])
        self.check(0)

    def test_complete_orders_distinguish_ingredients(self):
        self.turn.update(prompt="Un té con leche, por favor.",
                         translation="A tea with sugar, please.")
        self.assertIn("turns[0].translation", self.check())

    def test_paraphrases_and_spanish_letters(self):
        self.items[0].update(target="Son las nueve menos diez.", english="It's ten to nine.",
                             alternatives=["Son las ocho y cincuenta."])
        self.items[1].update(target="Una caña", english="A small beer")
        self.items[2].update(target="Una cana", english="A gray hair")
        self.items[3].update(target="Buenos días", english="Good morning",
                             alternatives=["¡Buen día!"])
        self.check(0)

    def test_multiword_translations_do_not_require_a_literal_gloss(self):
        self.items[0].update(
            target="Una tostada, por favor.", english="A slice of toast, please.",
            alternatives=["Por favor, una tostada.", "Una rebanada de pan tostado, por favor."],
        )
        self.items[1].update(target="Un café solo.", english="A black coffee.",
                             alternatives=["Un café sin leche."])
        self.items[2].update(target="De nada.", english="No problem.",
                             alternatives=["No hay de qué."])
        self.turn.update(prompt="¿Quiere agua sin gas?", translation="Would you like still water?")
        self.check(0)

    def test_conversation_needs_words_on_both_sides(self):
        self.turn.update(prompt="¿?", translation="…")
        output = self.check()
        self.assertIn("turns[0].prompt", output)
        self.assertIn("turns[0].translation", output)

    def test_normalized_duplicates_in_both_directions(self):
        self.items[2]["target"] = " UN   CAFE\u0301? "
        self.items[3]["english"] = "ALL good"
        output = self.check()
        for field in ("items[1].target", "items[2].target", "items[0].english", "items[3].english"):
            self.assertIn(field, output)

    def test_variants_cannot_duplicate_or_steal_another_answer(self):
        self.items[0]["alternatives"] += ["TODO bien", "Un cafe!"]
        self.items[2]["alternatives"] = ["Muy bien!", "pa’l agua", "PA'L AGUA", "pa l agua"]
        output = self.check()
        for field in ("items[0].alternatives[1]", "items[0].alternatives[2]",
                      "items[2].alternatives[0]", "items[2].alternatives[2]",
                      "items[2].alternatives[3]"):
            self.assertIn(field, output)

    def test_scene_titles_and_replies_are_unique_in_their_own_scope(self):
        self.files["conversations/es.json"]["scenes"].append(dict(self.scene, title="CAFE\u0301!"))
        self.turn["replies"].append("un te")
        output = self.check()
        self.assertIn("scenes[1].title", output)
        self.assertIn("turns[0].replies[2]", output)

    def test_spoken_replies_treat_hyphens_as_boundaries(self):
        self.turn["replies"] = ["Teórico-práctico.", "Teórico práctico", "Sí"]
        output = self.check()
        self.assertIn("replies[1]", output)
        self.assertIn("replies[0]", output)

    def test_invisible_content_and_template_markers(self):
        self.lesson["title"] = "\u200b\ufeff"
        self.turn.update(hint="[PLACEHOLDER]", tip="TODO", prompt="Say ${reply}")
        output = self.check()
        for field in ("lessons[0].title", "turns[0].hint", "turns[0].tip", "turns[0].prompt"):
            self.assertIn(field, output)

    def test_unresolved_markers_and_unanswerable_text(self):
        self.items[0]["tip"] = "TODO: translate"
        self.items[1]["target"] = "…!"
        self.items[2]["alternatives"] = ["TBD"]
        self.turn.update(hint="Try {{reply}}", translation="Hello, {name}!")
        output = self.check()
        for field in ("items[0].tip", "items[1].target", "alternatives[0]", "hint", "translation"):
            self.assertIn(field, output)

    def test_long_text_gets_separate_nonblocking_samples(self):
        self.items[1]["target"] = "Un café " * 25
        self.turn["prompt"] = "¿Y tú? " * 30
        output = self.check(0)
        self.assertIn("360dp", output)
        self.assertIn("items[1].target", output)
        self.assertIn("turns[0].prompt", output)
        self.assertIn("Un café", output)
        self.assertNotIn(self.turn["prompt"].strip(), output)


if __name__ == "__main__":
    unittest.main()
