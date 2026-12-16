#!/usr/bin/env python3
"""
Mission B netlog.py
Logs cumulative network counters once per second.
Raw output must never be edited.
"""
import argparse
import csv
import datetime
import hashlib
import os
import platform
import sys
import time

import psutil


def read_counters():
    c = psutil.net_io_counters()
    if c is None:
        raise RuntimeError("psutil.net_io_counters() returned None")
    return c.bytes_sent, c.bytes_recv, c.packets_sent, c.packets_recv


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True, help="output CSV path, e.g. Team4_MissionB/session1/netlog.csv")
    ap.add_argument("--duration", type=float, default=3600.0, help="seconds; 2700=45 min, 3600=60 min")
    ap.add_argument("--interval", type=float, default=1.0, help="seconds between samples")
    args = ap.parse_args()

    if args.interval <= 0:
        sys.exit("--interval must be > 0")
    if os.path.exists(args.out):
        sys.exit(f"Refusing to overwrite existing file: {args.out}")

    out_dir = os.path.dirname(args.out)
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)

    start_wall = time.time()
    start_mono = time.monotonic()
    next_t = start_mono
    data_rows = 0

    with open(args.out, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow([
            "timestamp_iso",
            "epoch_s",
            "elapsed_s",
            "bytes_sent",
            "bytes_recv",
            "packets_sent",
            "packets_recv",
        ])
        f.flush()

        try:
            while True:
                now = time.monotonic()
                if now < next_t:
                    time.sleep(min(0.05, next_t - now))
                    continue

                bs, br, ps, pr = read_counters()
                wall = time.time()
                elapsed = now - start_mono

                w.writerow([
                    datetime.datetime.fromtimestamp(wall).astimezone().isoformat(timespec="seconds"),
                    f"{wall:.3f}",
                    f"{elapsed:.3f}",
                    bs,
                    br,
                    ps,
                    pr,
                ])
                f.flush()
                data_rows += 1

                next_t += args.interval
                if elapsed >= args.duration:
                    break
        except KeyboardInterrupt:
            print("Interrupted by user; partial raw log kept.", file=sys.stderr)

    sha = hashlib.sha256(open(args.out, "rb").read()).hexdigest()
    print("DONE")
    print("file:", args.out)
    print("data_rows:", data_rows)
    print("start:", datetime.datetime.fromtimestamp(start_wall).astimezone().isoformat(timespec="seconds"))
    print("end:", datetime.datetime.now().astimezone().isoformat(timespec="seconds"))
    print("duration_s:", f"{time.monotonic() - start_mono:.1f}")
    print("python:", platform.python_version())
    print("psutil:", psutil.__version__)
    print("platform:", platform.platform())
    print("sha256:", sha)


if __name__ == "__main__":
    main()