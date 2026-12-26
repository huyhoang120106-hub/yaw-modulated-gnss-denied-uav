"""M100 real-flight data (Rodrigues et al., Sci. Data 8:155, 2021; data doi 10.1184/R1/12683453, CC BY 4.0): dev / test split by DAY, from the flight
list only (parameters.csv; no flight file is read). Days with route R1-R7 or H flights, ordered by sha256('m100-split-v1' + date); the first 9 are dev, the
other 9 test. Usage: python3 -I m100_split.py parameters.csv data/m100_flights.csv"""
import hashlib, sys
import pandas as pd
p = pd.read_csv(sys.argv[1])
p = p[p.route.str.startswith('R') | (p.route == 'H')].copy()
days = sorted(p.date.unique(), key=lambda d: hashlib.sha256(('m100-split-v1' + d).encode()).hexdigest())
dev = set(days[:9])
p['split'] = ['dev' if d in dev else 'test' for d in p.date]
p.to_csv(sys.argv[2], index=False)
print(p.groupby('split').agg(flights=('flight', 'size'), days=('date', 'nunique')))
