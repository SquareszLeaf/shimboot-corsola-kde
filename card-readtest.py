#!/usr/bin/env python3
"""Read-only SD card check: read the same 4 GB three times and compare.

Usage: sudo python3 card-readtest.py /dev/rdisk4
Nothing is written to the card.
"""
import hashlib
import os
import sys
import time

CHUNK = 1 << 20
TOTAL = 4096  # MB
PASSES = 3

if len(sys.argv) != 2 or not sys.argv[1].startswith("/dev/rdisk"):
    sys.exit(__doc__)

fd = os.open(sys.argv[1], os.O_RDONLY)
results = []
for p in range(PASSES):
    hashes, errors, start = [], 0, time.time()
    for i in range(TOTAL):
        try:
            hashes.append(hashlib.md5(os.pread(fd, CHUNK, i * CHUNK)).digest())
        except OSError:
            hashes.append(None)
            errors += 1
        if i % 512 == 511:
            print(f"  pass {p + 1}: {i + 1}/{TOTAL} MB", flush=True)
    results.append(hashes)
    print(f"pass {p + 1}: {TOTAL / (time.time() - start):.0f} MB/s, read errors: {errors}")

differ = sum(1 for column in zip(*results) if len(set(column)) > 1)
print(f"\nRESULT: {differ} of {TOTAL} MB read differently between passes")
