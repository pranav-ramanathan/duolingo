"""Report course coverage and glossary gaps."""
import argparse
import json
from pathlib import Path
from common import ROOT, counts, load, recycling, tokens
from farm_tatoeba import TOPICS

def audit(course, glossary=None):
    units = course['units']
    lessons = [l for u in units for l in u['lessons']]
    items = [i for l in lessons for i in l['items']]
    vocabulary = counts(i['target'] for i in items)
    entries = glossary.get('entries', glossary) if glossary else {}
    topic_counts = {name: sum(bool(set(tokens(i['target'])) & keys) for i in items) for name, keys in TOPICS.items()}
    return {'units':len(units), 'lessons':len(lessons), 'items':len(items), **recycling(vocabulary),
            'topic_item_counts':topic_counts, 'missing_glossary_tokens':sorted(set(vocabulary)-set(entries)),
            'untranslated_glossary_tokens':sorted(w for w in vocabulary if w in entries and not entries[w].get('en'))}

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('course', type=Path, nargs='?', default=ROOT/'assets/course/es.json')
    p.add_argument('--glossary', type=Path, default=ROOT/'assets/glossary/es.json')
    args = p.parse_args()
    result = audit(load(args.course), load(args.glossary) if args.glossary.exists() else None)
    print(json.dumps(result, ensure_ascii=False, indent=2))
if __name__ == '__main__': main()
