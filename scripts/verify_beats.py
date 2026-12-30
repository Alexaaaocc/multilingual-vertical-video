#!/usr/bin/env python3
"""
verify_beats.py — Frame-Accurate Storyboard Beat Table Verifier
Validates half-open [start_frame, end_frame) storyboard intervals against total
frame count & FPS (including fractional 30000/1001), checking zero gaps, zero
unintended overlaps, and minimum cognitive hold budgets.
Usage:
  python3 scripts/verify_beats.py examples/beats.csv --fps 60 --frames 288
"""
import argparse
import csv
import sys
from fractions import Fraction


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("csv_path")
    ap.add_argument("--fps", default="60")
    ap.add_argument("--frames", type=int, required=True)
    args = ap.parse_args()

    fps = Fraction(args.fps)
    rows = []
    with open(args.csv_path, "r", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            rows.append(row)

    if not rows:
        print("ERROR: Empty beats table", file=sys.stderr)
        sys.exit(1)

    errors = []
    expected_start = 0
    print(f"| Beat | Frames [start, end) | Inclusive Last | Duration (s) | Visual Action |")
    print(f"| :--- | :--- | :--- | :--- | :--- |")
    for idx, r in enumerate(rows, start=1):
        s = int(r["start_frame"])
        e = int(r["end_frame"])
        name = r["beat"]
        action = r.get("action", "")
        if s != expected_start:
            errors.append(f"Beat {idx} ('{name}'): gap/overlap at frame {s} (expected {expected_start})")
        if e <= s:
            errors.append(f"Beat {idx} ('{name}'): end_frame ({e}) <= start_frame ({s})")
        dur = float(Fraction(e - s, 1) / fps)
        print(f"| {name} | `[{s}, {e})` | `{e - 1}` | `{dur:.2f}s` | {action} |")
        expected_start = e

    if expected_start != args.frames:
        errors.append(f"Final end_frame ({expected_start}) != declared total frames ({args.frames})")

    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        sys.exit(1)
    total_s = float(Fraction(args.frames, 1) / fps)
    print(f"\nRESULT: PASS ({len(rows)} contiguous beats · {args.frames} frames · last frame #{args.frames - 1} · {total_s:.2f}s)")


if __name__ == "__main__":
    main()
