import csv
import hashlib

p = "session1/netlog.csv"

with open(p, newline="", encoding="utf-8") as f:
    rows = list(csv.DictReader(f))

print("data_rows:", len(rows))
print("first:", rows[0])
print("last:", rows[-1])

for col in ["bytes_sent", "bytes_recv", "packets_sent", "packets_recv"]:
    v = [int(r[col]) for r in rows]
    print(col, "monotone:", all(b >= a for a, b in zip(v, v[1:])))

print("sha256:", hashlib.sha256(open(p, "rb").read()).hexdigest())