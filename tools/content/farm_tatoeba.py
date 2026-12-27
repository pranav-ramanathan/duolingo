"""Create review-only course candidates from attributed Tatoeba sentence exports.

Input is the Tatoeba sentences_detailed TSV (id, language, text, owner, dates,
license) and links TSV (id, linked id), optionally bzip2 compressed. Only rows
explicitly marked CC BY 2.0 FR with a named contributor are eligible.
"""
import argparse
import bz2
from collections import Counter, defaultdict
import json
from pathlib import Path
import re
from urllib.request import urlretrieve
from common import tokens, recycling

TOPICS = {
 'Health and pharmacy': {'médico','médica','farmacia','salud','medicina','dolor','enfermo'},
 'Numbers and dates': {'uno','dos','tres','cuatro','cinco','diez','fecha','enero','lunes','año'},
 'Colors and body': {'rojo','azul','verde','blanco','cuerpo','mano','cabeza','ojo'},
 'Hobbies and sports': {'deporte','fútbol','jugar','música','leer','baile','tenis'},
 'Nature': {'árbol','bosque','agua','animal','flor','naturaleza','montaña'},
 'Imperatives': {'mira','escucha','ven','abre','cierra','dime','haz'},
 'Ser and estar': {'soy','eres','es','somos','está','estoy','estás','están'},
 'Por and para': {'por','para'},
}
BAD = {'puta','puto','mierda','joder','coño','fuck','shit'}
REGIONAL = {'ustedes','vos','chévere','ahorita'}

def acceptable(es, en):
    words = tokens(es)
    all_words = set(words + tokens(en))
    return (2 <= len(words) <= 12 and len(es) <= 120 and len(en) <= 160
            and not re.search(r'https?://|www\.|\S+@\S+', es + ' ' + en, re.I)
            and not (all_words & (BAD | REGIONAL)) and bool(tokens(en))
            and not re.search(r'\d', es) and not re.search(r'[^\w\s¿?¡!.,;:—\-\'"áéíóúüñÁÉÍÓÚÜÑ]', es)
            and es.count('¿') <= es.count('?') and es.count('¡') <= es.count('!')
            and not (set(words) & {'the','and','with','this','that','you'}))

def cefr(text):
    words = tokens(text)
    if any(re.search(r'(ría|rías|rían|iese|iera|iesen|iéramos)$', w) for w in words) or len(words) > 10 or sum(w in {'que','aunque','cuando','porque','si'} for w in words) >= 2:
        return 'B1'
    if any(re.search(r'(aba|aban|aste|aron|ieron|é|ó|aremos|erá)$', w) for w in words) or len(words) > 7 or any(len(w) >= 10 for w in words):
        return 'A2'
    return 'A1'

def open_text(path):
    return bz2.open(path, 'rt', encoding='utf-8') if str(path).endswith('.bz2') else open(path, encoding='utf-8')

def read_sentences(path):
    result = {}
    with open_text(path) as stream:
        for line in stream:
            row = line.rstrip('\n').split('\t')
            if len(row) < 7: continue
            ident, lang, text, owner = row[:4]
            license_name = row[6].strip().lower().rstrip('/')
            if lang in {'spa','eng'} and owner and owner != r'\N' and (license_name in {'cc-by 2.0 fr', 'cc by 2.0 fr', 'https://creativecommons.org/licenses/by/2.0/fr'}):
                result[ident] = (lang, text, owner)
    return result

def candidates(sentences, links):
    rows = read_sentences(sentences)
    seen = set()
    with open_text(links) as stream:
        for line in stream:
            ids = line.strip().split('\t')
            if len(ids) != 2 or any(i not in rows for i in ids): continue
            a, b = (rows[i] for i in ids)
            if a[0] == 'eng' and b[0] == 'spa': a,b = b,a; ids.reverse()
            if (a[0], b[0]) != ('spa','eng') or tuple(ids) in seen or not acceptable(a[1],b[1]): continue
            seen.add(tuple(ids))
            yield {'target':a[1], 'english':b[1], 'tip':'Editorial review required.', 'alternatives':[],
                   'source': [{'id':ids[0], 'contributor':a[2]}, {'id':ids[1], 'contributor':b[2]}]}

def make_units(items, lesson_size=5):
    groups = defaultdict(list)
    for item in items:
        words = set(tokens(item['target']))
        topic = next((name for name, keys in TOPICS.items() if words & keys), 'Everyday life')
        groups[(topic, cefr(item['target']))].append(item)
    units = []
    history = Counter()
    for (topic, level), pool in sorted(groups.items()):
        lessons = []
        while pool:
            # Prefer sentences reusing words from previous lessons; never fabricate repetitions.
            pool.sort(key=lambda x: (-len(set(tokens(x['target'])) & set(history)), x['target'], x['english']))
            batch, pool = pool[:lesson_size], pool[lesson_size:]
            lessons.append({'title':f'{topic} {len(lessons)+1}', 'items':batch})
            history.update(w for item in batch for w in tokens(item['target']))
        units.append({'title':topic, 'guide':'Candidates require editorial and attribution review.', 'cefr':level, 'lessons':lessons})
    return units

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--sentences', required=True, help='Local TSV/bz2 or HTTPS URL')
    p.add_argument('--links', required=True, help='Local TSV/bz2 or HTTPS URL')
    p.add_argument('--output', type=Path, required=True)
    args = p.parse_args()
    from tempfile import TemporaryDirectory
    with TemporaryDirectory() as tmp:
        def local(source, name):
            if source.startswith('https://'):
                path = Path(tmp) / (name + ('.bz2' if source.split('?')[0].endswith('.bz2') else '.tsv'))
                urlretrieve(source, path)
                return path
            return Path(source)
        units = make_units(list(candidates(local(args.sentences, 'sentences'), local(args.links, 'links'))))
    metrics = recycling(Counter(w for u in units for l in u['lessons'] for i in l['items'] for w in tokens(i['target'])))
    output = {'code':'es','name':'Spanish','locale':'es-ES','units':units,'recycling':metrics,
              'attribution':{'source':'Tatoeba contributors', 'url':'https://tatoeba.org/', 'license':'CC BY 2.0 FR', 'license_url':'https://creativecommons.org/licenses/by/2.0/fr/', 'modifications':'Selected and grouped; sentence text unchanged.', 'notice':'Retain sentence IDs and contributor credits; review all content before distribution.'}}
    args.output.write_text(json.dumps(output, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')
    print(json.dumps(metrics))
if __name__ == '__main__': main()
