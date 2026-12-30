"""Print gate for the S7 / S8 build chain (S7_data_criteria.md section 4, B1).

Say(strict) prints a line only if it matches LINE_RE; in strict (S8) mode a line outside it raises BlindPrintError, so a value
such as a wind speed (decimal point, 'm/s') can never reach stdout / stderr (the logs of the run are public). The expression allows
words, integers, '_', ':', '/', '(', ')', '=', '-' and spaces; there is no '.' in it, so no decimal number can pass.
"""
import re
import sys

LINE_RE = re.compile(r'^[A-Za-z0-9_ :/()=-]*$')
BAD_WORDS = ('m/s',)


class BlindPrintError(RuntimeError):
    pass


def line_ok(line):
    return bool(LINE_RE.match(line)) and not any(w in line for w in BAD_WORDS)


class Say:
    def __init__(self, strict, stream=None):
        self.strict = strict
        self.stream = stream or sys.stdout

    def __call__(self, *parts):
        line = ' '.join(str(p) for p in parts)
        for one in line.split('\n'):
            if self.strict and not line_ok(one):
                raise BlindPrintError('line refused by the S8 print gate')
        print(line, file=self.stream, flush=True)
