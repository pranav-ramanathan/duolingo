"""Shared Spanish text extraction and curriculum metrics."""
import json
import re
import unicodedata
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORD = re.compile(r"[^\W\d_]+(?:['’][^\W\d_]+)?", re.UNICODE)

def tokens(text):
    return WORD.findall(unicodedata.normalize('NFC', text).lower())

def load(path):
    return json.loads(Path(path).read_text(encoding='utf-8'))

def spanish_texts(assets):
    course = load(assets / 'course/es.json')
    for unit in course['units']:
        for lesson in unit['lessons']:
            for item in lesson['items']:
                yield item['target']
                yield from item.get('alternatives', [])
    for scene in load(assets / 'conversations/es.json')['scenes']:
        for turn in scene['turns']:
            yield turn['prompt']
            yield from turn['replies']
    for episode in load(assets / 'library/es.json')['episodes']:
        for line in episode['lines']:
            yield line['text']

def counts(texts):
    return Counter(word for text in texts for word in tokens(text))

def recycling(counter):
    n = len(counter)
    return {'unique_forms': n, 'hapax': sum(v == 1 for v in counter.values()),
            'hapax_percent': round(100 * sum(v == 1 for v in counter.values()) / n, 2) if n else 0,
            'forms_seen_at_least_twice': sum(v >= 2 for v in counter.values())}
