"""Stage ENV-H check V0 (revision 1, analysis/staged/env/ENVH_criteria.md): the rerun reproduces the
ENV-G flights of E0 and kdall. Compares the per-cell E0 / kdall medians (T50, e300, along-track at
120 s, speed ratio, coverage) printed by envg_summary on the ENV-H files with the committed
ENV-G output, at the printed precision.
Usage: python3 envh_v0.py <committed ENVG_summary_output.txt> <envg_summary output on the ENV-H files>
"""
import re
import sys


def cells(path):
    out, cur = {}, None
    for ln in open(path):
        m = re.match(r'^ (\S+_v5_base_Y0)\s*$', ln)
        if m:
            cur = m.group(1)
            continue
        if cur and ln.strip().startswith('T50'):
            parts = [p.strip() for p in ln.strip().split('|')]
            vals = {}
            for p in parts:
                k, rest = p.split(' ', 1)
                v = [x.strip() for x in rest.split('/')]
                vals[k] = v[:2]          # E0, kdall
            out[cur] = vals
            cur = None
    return out


a, b = cells(sys.argv[1]), cells(sys.argv[2])
bad = []
for c in sorted(a):
    for k in a[c]:
        if c not in b or b[c].get(k) != a[c][k]:
            bad.append('%s %s: ENV-G %s, ENV-H %s' % (c, k, a[c][k], b.get(c, {}).get(k)))
print('V0 cells compared %d; mismatches %d' % (len(a), len(bad)))
for x in bad:
    print('  ' + x)
print('V0: %s' % ('PASS' if a and not bad else 'FAIL'))
sys.exit(0 if a and not bad else 1)
