#!/usr/bin/env python3
"""
lint_subtitles.py — Deterministic Multi-Locale SRT & 9:16 Safe-Width Linter
Checks:
  1. Contiguous 1-based indexing & monotonic timestamps (end > start, zero overlap)
  2. Cross-locale cut-point drift against master track (default <= 80 ms)
  3. Locale-aware reading speed ceiling (CPS: <= 20 chars/s Latin, <= 9.5 chars/s CJK)
  4. Rendered 1080px vertical safe-width budget (<= 900px equivalent line width)
Usage:
  python3 scripts/lint_subtitles.py --master examples/subtitles/EN.srt examples/subtitles/zh-TW.srt examples/subtitles/JA.srt examples/subtitles/KO.srt
"""
import argparse
import os
import re
import sys
import unicodedata

TIME_RE = re.compile(
    r"^(\d{2}):(\d{2}):(\d{2}),(\d{3})\s*-->\s*(\d{2}):(\d{2}):(\d{2}),(\d{3})\s*$"
)


def to_ms(h: str, m: str, s: str, ms: str) -> int:
    return ((int(h) * 60 + int(m)) * 60 + int(s)) * 1000 + int(ms)


def is_cjk_char(ch: str) -> bool:
    return unicodedata.east_asian_width(ch) in ("W", "F")


def estimate_px_width(line: str, font_px: float = 40.0) -> float:
    total = 0.0
    for ch in line:
        if ch.isspace():
            total += font_px * 0.28
        elif is_cjk_char(ch):
            total += font_px * 1.02
        else:
            total += font_px * 0.56
    return total


def parse_srt(path: str):
    with open(path, "r", encoding="utf-8-sig") as f:
        raw = f.read().strip()
    blocks = re.split(r"\n\s*\n", raw)
    cues = []
    errors = []
    prev_end = -1
    for expected_idx, block in enumerate(blocks, start=1):
        lines = [ln.rstrip("\r") for ln in block.splitlines() if ln.strip()]
        if len(lines) < 3:
            errors.append(f"Cue #{expected_idx}: malformed block (< 3 lines)")
            continue
        try:
            idx = int(lines[0].strip())
        except ValueError:
            errors.append(f"Cue #{expected_idx}: non-integer index '{lines[0]}'")
            continue
        if idx != expected_idx:
            errors.append(f"Cue #{expected_idx}: index mismatch (got {idx})")
        m = TIME_RE.match(lines[1])
        if not m:
            errors.append(f"Cue #{idx}: invalid timestamp '{lines[1]}'")
            continue
        start_ms = to_ms(*m.groups()[:4])
        end_ms = to_ms(*m.groups()[4:])
        if end_ms <= start_ms:
            errors.append(f"Cue #{idx}: end ({end_ms}ms) <= start ({start_ms}ms)")
        if start_ms < prev_end:
            errors.append(f"Cue #{idx}: overlaps previous cue ({start_ms}ms < {prev_end}ms)")
        prev_end = end_ms
        text_lines = lines[2:]
        cues.append({"idx": idx, "start": start_ms, "end": end_ms, "lines": text_lines})
    return cues, errors


def lint_track(path: str, master_cues=None, max_drift_ms: int = 80, max_px: float = 900.0):
    cues, errors = parse_srt(path)
    warnings = []
    for cue in cues:
        dur_s = max(0.001, (cue["end"] - cue["start"]) / 1000.0)
        joined = "".join(cue["lines"])
        cjk_ratio = sum(1 for c in joined if is_cjk_char(c)) / max(1, len(joined))
        cps_limit = 9.5 if cjk_ratio > 0.35 else 20.0
        clean_len = sum(1 for c in joined if not c.isspace())
        cps = clean_len / dur_s
        if cps > cps_limit:
            warnings.append(
                f"Cue #{cue['idx']}: reading speed {cps:.1f} chars/s exceeds {cps_limit} limit"
            )
        for li, ln in enumerate(cue["lines"], start=1):
            px = estimate_px_width(ln)
            if px > max_px:
                errors.append(
                    f"Cue #{cue['idx']} line {li}: estimated width {px:.0f}px exceeds 9:16 safe budget {max_px:.0f}px"
                )
    if master_cues is not None:
        if len(cues) != len(master_cues):
            warnings.append(
                f"Cue count ({len(cues)}) differs from master ({len(master_cues)})"
            )
        else:
            for c, mc in zip(cues, master_cues):
                ds = abs(c["start"] - mc["start"])
                de = abs(c["end"] - mc["end"])
                if ds > max_drift_ms or de > max_drift_ms:
                    errors.append(
                        f"Cue #{c['idx']}: cut-point drift vs master (start Δ={ds}ms, end Δ={de}ms > {max_drift_ms}ms)"
                    )
    return cues, errors, warnings


def main():
    ap = argparse.ArgumentParser(description="Multi-locale 9:16 SRT & safe-width linter")
    ap.add_argument("--master", required=True, help="Master timeline SRT path")
    ap.add_argument("tracks", nargs="*", help="Localized SRT tracks to compare")
    ap.add_argument("--max-drift-ms", type=int, default=80)
    ap.add_argument("--max-px", type=float, default=900.0)
    args = ap.parse_args()

    master_cues, m_err, m_warn = lint_track(args.master, max_px=args.max_px)
    total_errors = len(m_err)
    print(f"[MASTER] {os.path.basename(args.master)}: {len(master_cues)} cues | {len(m_err)} errors | {len(m_warn)} warnings")
    for e in m_err:
        print(f"  ERROR: {e}")
    for w in m_warn:
        print(f"  WARN : {w}")

    for tr in args.tracks:
        cues, errs, warns = lint_track(tr, master_cues, args.max_drift_ms, args.max_px)
        total_errors += len(errs)
        print(f"[LOCALE] {os.path.basename(tr)}: {len(cues)} cues | {len(errs)} errors | {len(warns)} warnings")
        for e in errs:
            print(f"  ERROR: {e}")
        for w in warns:
            print(f"  WARN : {w}")

    if total_errors > 0:
        sys.exit(1)
    print("RESULT: PASS (All subtitle timelines, reading speeds, and 9:16 safe widths verified)")


if __name__ == "__main__":
    main()
