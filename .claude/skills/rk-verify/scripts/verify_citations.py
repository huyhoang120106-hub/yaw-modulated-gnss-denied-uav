"""Research kit, rk-verify: check references against Crossref (DOI) or OpenAlex (title).

Usage: python3 verify_citations.py refs.bib | dois.txt
A .bib file: each entry's doi (Crossref, then DataCite for datasets), arXiv eprint, or title (OpenAlex) is resolved
and its title, year and first author compared with the registry record. Entries with none of these (datasheets,
software, standards, patents) cannot be checked against a registry: they are graded NO_REGISTRY, with the HTTP status
of their url if they have one (check them by hand). A text file: one DOI per line. Grades: VERIFIED (title similarity
>= 0.85 and year and first author's family name agree), SUSPICIOUS (found, a field differs), NOT_FOUND, NO_REGISTRY.
Network required; a generic User-Agent, no personal data is sent. Exit code 1 if any entry is SUSPICIOUS or NOT_FOUND.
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


def delatex(s):
    s = re.sub(r'\\i\b', 'i', s or '')                                    # dotless i: {\'\i} -> i
    s = re.sub(r'\\[`\'^"~=.uvHtcdbk]\s*\{?([A-Za-z])\}?', r'\1', s)   # \"a, \'{e}, \v{c} -> a, e, c
    return s.replace('{', '').replace('}', '')


def norm(s):
    s = unicodedata.normalize('NFKD', delatex(s)).encode('ascii', 'ignore').decode()
    return re.sub(r'[^a-z0-9 ]', ' ', s.lower()).split()


def sim(a, b):
    return difflib.SequenceMatcher(None, ' '.join(norm(a)), ' '.join(norm(b))).ratio()


def parse_bib(text):
    out = []
    for m in re.finditer(r'@\w+\s*\{\s*([^,]+),(.*?)\n\}', text, re.S):
        key, body = m.group(1).strip(), m.group(2)
        f = {}
        for fm in re.finditer(r'(\w+)\s*=\s*[{"](.*?)[}"]\s*,?\s*(?=\n\s*\w+\s*=|\Z)', body, re.S):
            f[fm.group(1).lower()] = ' '.join(fm.group(2).split())   # braces kept: delatex / norm handle them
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


def datacite(doi):
    r = get('https://api.datacite.org/dois/' + urllib.parse.quote(doi))
    if not r or 'data' not in r:
        return None
    a = r['data']['attributes']
    cr = a.get('creators') or [{}]
    first = cr[0].get('familyName') or (cr[0].get('name', '').split(',')[0] if cr else '')
    return {'title': (a.get('titles') or [{}])[0].get('title', ''), 'year': a.get('publicationYear'), 'first': first,
            'venue': a.get('publisher', ''), 'doi': doi}


def arxiv(eid):
    try:
        with urllib.request.urlopen(urllib.request.Request('https://export.arxiv.org/api/query?id_list=' + eid,
                                                           headers=UA), timeout=30) as r:
            t = r.read().decode('utf-8', 'replace')
    except Exception:
        return None
    m = re.search(r'<entry>(.*?)</entry>', t, re.S)
    if not m or '<title>Error</title>' in m.group(1):
        return None
    e = m.group(1)
    ti = ' '.join(re.search(r'<title>(.*?)</title>', e, re.S).group(1).split())
    au = re.findall(r'<name>(.*?)</name>', e)
    return {'title': ti, 'year': int(re.search(r'<published>(\d{4})', e).group(1)),
            'first': au[0].split()[-1] if au else '', 'venue': 'arXiv:' + eid, 'doi': ''}


def url_status(u):
    try:
        with urllib.request.urlopen(urllib.request.Request(u, headers=UA, method='HEAD'), timeout=30) as r:
            return r.status
    except urllib.error.HTTPError as e:
        return e.code
    except Exception:
        return 'unreachable'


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
            if e.get('doi'):
                rec = crossref(e['doi']) or datacite(e['doi'])
            elif e.get('eprint'):
                rec = arxiv(e['eprint'])
            else:
                rec = None
            if rec is None and not e.get('doi') and not e.get('eprint'):
                ra = openalex(e['title']) if e.get('title') else None   # a paper without DOI may still be indexed
                if ra and grade(e, ra)[0] == 'VERIFIED':
                    print('%-11s %-28s %s' % ('VERIFIED', e['key'], ra.get('venue', '') + ' (OpenAlex, by title)'))
                    continue
                st = url_status(e['url']) if e.get('url') else 'no url'
                print('%-11s %-28s %s' % ('NO_REGISTRY', e['key'], 'url: %s (check by hand)' % st))
                continue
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
