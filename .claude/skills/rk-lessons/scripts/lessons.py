"""Research kit, rk-lessons: a persistent, time-weighted lesson store (one JSON object per line).

  python3 lessons.py add FILE --category C --severity S --lesson TEXT --mitigation TEXT [--source TEXT] [--date YYYY-MM-DD]
  python3 lessons.py top FILE [--category C] [--n 8] [--half-life 30] [--today YYYY-MM-DD]
Weight w = s * exp(-ln 2 * age_days / T_half) (AutoResearchClaw, arXiv 2605.20025, eq. 1).
"""
import datetime
import json
import math
import sys

CATS = ('claims', 'plan', 'stats', 'data', 'code', 'run', 'tooling', 'literature', 'communication')


def opt(args, name, default=None):
    if name in args:
        i = args.index(name)
        v = args[i + 1]
        del args[i:i + 2]
        return v
    return default


def weight(lesson, today, half_life):
    age = (today - datetime.date.fromisoformat(lesson['date'])).days
    return float(lesson['severity']) * math.exp(-math.log(2) * max(age, 0) / half_life)


def load(path):
    try:
        return [json.loads(l) for l in open(path, encoding='utf-8') if l.strip()]
    except FileNotFoundError:
        return []


def main(argv):
    cmd, path, args = argv[1], argv[2], list(argv[3:])
    if cmd == 'add':
        cat = opt(args, '--category')
        assert cat in CATS, 'category must be one of %s' % (CATS,)
        sev = float(opt(args, '--severity'))
        assert 0 < sev <= 1, 'severity in (0, 1]'
        rec = {'date': opt(args, '--date', datetime.date.today().isoformat()), 'category': cat, 'severity': sev,
               'lesson': opt(args, '--lesson'), 'mitigation': opt(args, '--mitigation'), 'source': opt(args, '--source', '')}
        assert rec['lesson'] and rec['mitigation'], 'lesson and mitigation are required'
        with open(path, 'a', encoding='utf-8') as f:
            f.write(json.dumps(rec, ensure_ascii=False) + '\n')
        print('added (%s, s %.1f): %s' % (cat, sev, rec['lesson']))
    elif cmd == 'top':
        cat = opt(args, '--category')
        n = int(opt(args, '--n', 8))
        hl = float(opt(args, '--half-life', 30))
        today = datetime.date.fromisoformat(opt(args, '--today', datetime.date.today().isoformat()))
        L = [l for l in load(path) if cat is None or l['category'] == cat]
        L.sort(key=lambda l: -weight(l, today, hl))
        for l in L[:n]:
            print('[%.2f] (%s, %s) %s -> %s' % (weight(l, today, hl), l['category'], l['date'], l['lesson'], l['mitigation']))
        if not L:
            print('no lessons%s' % (' in ' + cat if cat else ''))
    else:
        raise SystemExit(__doc__)


if __name__ == '__main__':
    main(sys.argv)
