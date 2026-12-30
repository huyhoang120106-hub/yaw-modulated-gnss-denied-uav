"""Test-day guard for every wind fetch / build script (analysis/staged/env/S7_data_criteria.md, ticket T2, check B3).

The only authority on which side a day belongs to is the split column of data/{motus,asit,wfip2}_days.csv (rule R4).
Without the explicit S8 flag a day is allowed only if its split starts with 'calibration'; a test day raises
TestDayError (a PermissionError). With the S8 flag only days whose split starts with 'test' are allowed (the two
kinds never mix). A day that is not in the list, or is 'unused', is refused in both modes. Standard library only.
"""
import csv
import os

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, '..', '..', 'data')
LISTS = {'motus': 'motus_days.csv', 'asit': 'asit_days.csv', 'wfip2': 'wfip2_days.csv'}


class TestDayError(PermissionError):
    """A test-side day was requested without the explicit S8 flag (or a calibration day with it)."""


def list_key(source):
    """'motus' / 'asit' / 'wfip2' from a source name such as 'wfip2_z21_son21m'."""
    for k in LISTS:
        if source == k or source.startswith(k + '_'):
            return k
    raise ValueError('source %r has no day list (R4 split): refused' % source)


def norm_day(day):
    """yyyymmdd from 'yyyy-mm-dd' or 'yyyymmdd'."""
    d = day.strip().replace('-', '')
    if len(d) != 8 or not d.isdigit():
        raise ValueError('bad day %r (use yyyymmdd or yyyy-mm-dd)' % day)
    return d


def iso_day(day):
    d = norm_day(day)
    return '%s-%s-%s' % (d[:4], d[4:6], d[6:])


def split_table(source, data_dir=None):
    """{yyyymmdd: split} of the source's day list."""
    path = os.path.join(data_dir or DATA, LISTS[list_key(source)])
    with open(path, newline='') as f:
        return {norm_day(r['day']): r['split'] for r in csv.DictReader(f)}


def check_day(source, day, s8=False, data_dir=None):
    """Return the day's split, or raise. Call this before any network access or file read of wind."""
    d = norm_day(day)
    sp = split_table(source, data_dir).get(d)
    if sp is None:
        raise ValueError('day %s is not in the %s day list: refused' % (d, list_key(source)))
    if s8:
        if not sp.startswith('test'):
            raise TestDayError('day %s is %s: the S8 flag reads test days only' % (d, sp))
    elif sp.startswith('test'):
        raise TestDayError('day %s is a test day: refused without the explicit S8 flag (--s8)' % d)
    elif not sp.startswith('calibration'):
        raise ValueError('day %s is %s: not used' % (d, sp))
    return sp


def read_days_file(path):
    """One day per line (yyyymmdd or yyyy-mm-dd); blank lines and '#' comments ignored."""
    out = []
    with open(path) as f:
        for line in f:
            line = line.split('#')[0].strip()
            if line:
                out.append(norm_day(line))
    return out


def select_days(source, days_file=None, s8=False, data_dir=None):
    """Sorted yyyymmdd days to process. With a days file: exactly its days, each checked (a refused day raises, nothing is
    silently dropped). Without: every day of the list on the allowed side (calibration days, or test days with s8)."""
    if days_file is not None:
        days = sorted(set(read_days_file(days_file)))
        for d in days:
            check_day(source, d, s8, data_dir)
        return days
    out = []
    for d, sp in split_table(source, data_dir).items():
        try:
            check_day(source, d, s8, data_dir)
        except (TestDayError, ValueError):
            continue
        out.append(d)
    return sorted(out)
