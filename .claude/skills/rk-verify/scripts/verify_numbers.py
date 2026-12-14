"""Research kit, rk-verify: every number in a report must be traceable to an output file.

Usage: python3 verify_numbers.py REPORT.md OUTPUT [OUTPUT ...] [--min-int N] [--allow a,b,c] [--allow-file F]
Extracts the numbers of the report (decimals; integers >= --min-int, default 10; thousands separators and a
leading minus handled; numbers inside `code`, URLs, dates yyyy-mm-dd and commit hashes skipped) and matches each to a
number of the outputs within the rounding of its written precision (1.21 matches 1.2149; 54 matches 53.6; a percentage
"12 %" also matches the fraction 0.12). Prints the unmatched ones with their line; exit code 1 if any.
"""
import re
import sys

NUM = re.compile(r'(?<![\w.])[-−]?\d{1,3}(?:,\d{3})+(?:\.\d+)?(?![\w])|(?<![\w.])[-−]?\d+(?:\.\d+)?(?![\w])')
SKIP = [re.compile(p) for p in (r'`[^`]*`', r'https?://\S+', r'#[0-9a-fA-F]{3,8}\b', r'\b\d{4}-\d{2}-\d{2}\b', r'\b[0-9a-f]{7,40}\b',
                                r'\(\d+[a-z]?\)', r'\b[A-Z]{1,4}\d+[a-z]?\b')]


def numbers(text):
    out = []
    for m in NUM.finditer(text):
        s = m.group(0).replace('−', '-').replace(',', '')
        dec = len(s.split('.')[1]) if '.' in s else 0
        out.append((float(s), dec, m.start()))
    return out


def scrub(line):
    for p in SKIP:
        line = p.sub(lambda m: ' ' * len(m.group(0)), line)
    return line


def matches(x, dec, pool, pct):
    tol = 0.5 * 10 ** (-dec) + 1e-12
    for v in pool:
        if abs(v - x) <= tol or abs(abs(v) - abs(x)) <= tol:
            return True
        if pct and abs(100 * v - x) <= tol:
            return True
    return False


def main(argv):
    args = [a for a in argv[1:]]
    min_int = 10
    allow = set()
    if '--min-int' in args:
        i = args.index('--min-int'); min_int = float(args[i + 1]); del args[i:i + 2]
    if '--allow' in args:
        i = args.index('--allow'); allow |= {float(x) for x in args[i + 1].split(',') if x}; del args[i:i + 2]
    if '--allow-file' in args:
        i = args.index('--allow-file')
        allow |= {v for v, _, _ in numbers(open(args[i + 1], encoding='utf-8', errors='replace').read())}
        del args[i:i + 2]
    report, outs = args[0], args[1:]
    pool = set()
    for f in outs:
        pool |= {v for v, _, _ in numbers(open(f, encoding='utf-8', errors='replace').read())}
    pool |= allow
    bad = []
    n = 0
    for ln, line in enumerate(open(report, encoding='utf-8', errors='replace'), 1):
        clean = scrub(line)
        for v, dec, pos in numbers(clean):
            if dec == 0 and abs(v) < min_int:
                continue
            n += 1
            pct = '%' in clean[pos:pos + 12]
            if not matches(v, dec, pool, pct):
                bad.append((ln, v, line.strip()[:110]))
    print('%s: %d numbers checked against %d output file(s); %d unmatched' % (report, n, len(outs), len(bad)))
    for ln, v, txt in bad:
        print('  line %d: %g   | %s' % (ln, v, txt))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
