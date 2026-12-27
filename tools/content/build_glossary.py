"""Build a reviewable surface-form glossary from local course data and optional Kaikki JSONL."""
import argparse
import json
from pathlib import Path
from common import ROOT, counts, load, spanish_texts, tokens

def build(assets, kaikki=None):
    vocabulary = counts(spanish_texts(assets))
    entries = {w: {'lemma':w, 'pos':'unknown', 'en':[], 'review_required':True} for w in sorted(vocabulary)}
    # A one-word bilingual pair is unambiguous at sentence level; never assign
    # an entire sentence translation to each of its words.
    course = load(assets / 'course/es.json')
    for unit in course['units']:
        for lesson in unit['lessons']:
            for item in lesson['items']:
                es, en = tokens(item['target']), tokens(item['english'])
                if len(es) == len(en) == 1 and es[0] in entries:
                    entries[es[0]].update(en=[item['english']], review_required=True)
    used_wiktionary = False
    if kaikki:
        with open(kaikki, encoding='utf-8') as f:
            for line in f:
                row = json.loads(line)
                lemma = row.get('word', '')
                senses = row.get('senses', [])
                glosses = [g for sense in senses for g in sense.get('glosses', []) if isinstance(g, str)]
                if not glosses: continue
                forms = [lemma] + [form.get('form', '') for form in row.get('forms', [])]
                for form in forms:
                    key = form.lower()
                    if key in entries and len(tokens(key)) == 1 and tokens(key)[0] == key:
                        entries[key] = {'lemma':lemma, 'pos':row.get('pos','unknown'), 'en':glosses[:3], 'review_required':True}
                        used_wiktionary = True
    metadata = {'sources':['Senda course'], 'notice':'Empty English lists are unresolved; all entries require editorial review.'}
    if used_wiktionary:
        metadata.update(sources=['Senda course','Wiktionary contributors via Kaikki.org'], license='CC BY-SA 4.0', license_url='https://creativecommons.org/licenses/by-sa/4.0/', source_url='https://kaikki.org/', modifications='Selected surface forms and glosses; mapping may be incomplete.')
    return {'metadata':metadata, 'entries':entries}

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--assets', type=Path, default=ROOT / 'assets')
    p.add_argument('--kaikki', type=Path)
    p.add_argument('--output', type=Path, default=ROOT / 'assets/glossary/es.json')
    args = p.parse_args()
    result = build(args.assets, args.kaikki)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')
    print(f"{len(result['entries'])} forms; {sum(not v['en'] for v in result['entries'].values())} need translations")
if __name__ == '__main__': main()
