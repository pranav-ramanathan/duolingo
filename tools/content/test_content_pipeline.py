import bz2
import json
from pathlib import Path
import tempfile
import unittest
from common import counts, recycling
from farm_tatoeba import acceptable, cefr, candidates, make_units
from build_glossary import build
from audit_curriculum import audit

class PipelineTests(unittest.TestCase):
    def test_filter_and_levels(self):
        self.assertTrue(acceptable('Tengo una farmacia cerca.', 'I have a pharmacy nearby.'))
        for text in ['Visita https://example.com ahora', 'La puta farmacia', 'the cat and the dog']:
            self.assertFalse(acceptable(text, 'Something here.'))
        self.assertEqual(cefr('La casa es azul.'), 'A1')
        self.assertEqual(cefr('Yo caminaba mucho.'), 'A2')
        self.assertEqual(cefr('Yo viajaría mañana.'), 'B1')
    def test_sources_and_recycling(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d)
            with bz2.open(p/'s.bz2', 'wt') as f:
                f.write('1\tspa\tLa casa es azul.\tAna\tdate\tdate\tCC BY 2.0 FR\n2\teng\tThe house is blue.\tBob\tdate\tdate\tCC BY 2.0 FR\n3\teng\tBad license.\tBob\tdate\tdate\tCC BY-NC\n')
            (p/'l.tsv').write_text('1\t2\n1\t3\n2\t1\n')
            rows = list(candidates(p/'s.bz2', p/'l.tsv'))
            self.assertEqual(len(rows), 1)
            self.assertEqual(rows[0]['source'][0]['contributor'], 'Ana')
            self.assertTrue(make_units(rows))
        self.assertEqual(recycling(counts(['casa azul', 'casa roja']))['hapax_percent'], 66.67)
    def test_glossary_and_audit(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d)
            for name in ['course','conversations','library']: (p/name).mkdir()
            course = {'units':[{'lessons':[{'items':[{'target':'Casa azul', 'english':'Blue house', 'alternatives':['Casa roja']}]}]}]}
            (p/'course/es.json').write_text(json.dumps(course))
            (p/'conversations/es.json').write_text(json.dumps({'scenes':[{'turns':[{'prompt':'Hola', 'replies':['Casa']}]}]}))
            (p/'library/es.json').write_text(json.dumps({'episodes':[{'lines':[{'text':'Adiós'}]}]}))
            k = p/'kaikki.jsonl'; k.write_text(json.dumps({'word':'casa','pos':'noun','senses':[{'glosses':['house']}]})+'\n')
            glossary = build(p,k)
            self.assertEqual(set(glossary['entries']), {'casa','azul','roja','hola','adiós'})
            self.assertEqual(glossary['entries']['casa']['en'], ['house'])
            self.assertEqual(glossary['metadata']['license'], 'CC BY-SA 4.0')
            result = audit(course, glossary)
            self.assertEqual((result['units'], result['lessons'], result['items']), (1,1,1))
            self.assertEqual(result['missing_glossary_tokens'], [])
if __name__ == '__main__': unittest.main()
