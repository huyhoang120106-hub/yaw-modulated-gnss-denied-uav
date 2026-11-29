"""Research kit, rk-verify: check references against Crossref (DOI) or OpenAlex (title).

Usage: python3 verify_citations.py refs.bib | dois.txt
A .bib file: each entry's doi, title, year and first author are compared with the registry record. A text file: one
DOI per line (the record's metadata is printed). Grades: VERIFIED (title similarity >= 0.85 and year and first
author's family name agree), SUSPICIOUS (found, a field differs), NOT_FOUND. Network required; a generic User-Agent,
no personal data is sent. Exit code 1 if any entry is not VERIFIED.
"""
import difflib
import json
import re
import sys
import time
import unicodedata
import urllib.parse
import urllib.request

UA = {'User-Agent': 'research-kit-verify/1.0 (citation check)'}


def get(url):
    for k in range(3):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=30) as r:
                return json.load(r)
        except Exception:
            time.sleep(2 * (k + 1))
    return None


def norm(s):
    s = unicodedata.normalize('NFKD', s or '').encode('ascii', 'ignore').decode()
    return re.sub(r'[^a-z0-9 ]', ' ', s.lower()).split()


def sim(a, b):
    return difflib.SequenceMatcher(None, ' '.join(norm(a)), ' '.join(norm(b))).ratio()


def parse_bib(text):
    out = []
    for m in re.finditer(r'@\w+\s*\{\s*([^,]+),(.*?)\n\}', text, re.S):
        key, body = m.group(1).strip(), m.group(2)
        f = {}
        for fm in re.finditer(r'(\w+)\s*=\s*[{"](.*?)[}"]\s*,?\s*(?=\n\s*\w+\s*=|\Z)', body, re.S):
            f[fm.group(1).lower()] = re.sub(r'[{}]', '', ' '.join(fm.group(2).split()))
        f['key'] = key
        out.append(f)
    return out


def crossref(doi):
    r = get('https://api.crossref.org/works/' + urllib.parse.quote(doi))
    if not r:
        return None
    m = r['message']
    au = m.get('author') or [{}]
    yr = (m.get('issued', {}).get('date-parts') or [[None]])[0][0]
    return {'title': (m.get('title') or [''])[0], 'year': yr, 'first': au[0].get('family', ''),
            'venue': (m.get('container-title') or [''])[0], 'doi': m.get('DOI', doi)}


def openalex(title):
    r = get('https://api.openalex.org/works?per-page=1&search=' + urllib.parse.quote(title))
    if not r or not r.get('results'):
        return None
    w = r['results'][0]
    au = w.get('authorships') or [{}]
    name = (au[0].get('author') or {}).get('display_name', '') if au else ''
    return {'title': w.get('title') or '', 'year': w.get('publication_year'), 'first': name.split()[-1] if name else '',
            'venue': ((w.get('primary_location') or {}).get('source') or {}).get('display_name', ''),
            'doi': (w.get('doi') or '').replace('https://doi.org/', '')}


def grade(e, rec):
    if not rec:
        return 'NOT_FOUND', ''
    notes = []
    if e.get('title') and sim(e['title'], rec['title']) < 0.85:
        notes.append('title differs: "%s"' % rec['title'][:70])
    if e.get('year') and rec.get('year') and str(rec['year']) != e['year'][:4]:
        notes.append('year %s vs %s' % (e['year'], rec['year']))
    first = norm(e.get('author', '').split(' and ')[0].split(',')[0]) if e.get('author') else []
    if first and rec.get('first') and norm(rec['first']) and norm(rec['first'])[-1] not in first:
        notes.append('first author %s vs %s' % (' '.join(first), rec['first']))
    return ('SUSPICIOUS' if notes else 'VERIFIED'), '; '.join(notes)


def main(path):
    text = open(path, encoding='utf-8', errors='replace').read()
    bad = 0
    if path.endswith('.bib'):
        for e in parse_bib(text):
            rec = crossref(e['doi']) if e.get('doi') else (openalex(e['title']) if e.get('title') else None)
            g, note = grade(e, rec)
            bad += g != 'VERIFIED'
            print('%-11s %-28s %s' % (g, e['key'], note or (rec or {}).get('venue', '')))
    else:
        for doi in [l.strip() for l in text.splitlines() if l.strip()]:
            rec = crossref(doi)
            g = 'VERIFIED' if rec else 'NOT_FOUND'
            bad += g != 'VERIFIED'
            print('%-11s %s | %s | %s | %s' % (g, doi, (rec or {}).get('first', ''), (rec or {}).get('year', ''),
                                              (rec or {}).get('title', '')[:80]))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1]))
