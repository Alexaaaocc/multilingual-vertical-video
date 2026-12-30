#!/usr/bin/env python3
"""
lint_subtitles.py — Strict Multi-Locale SRT & 9:16 Safe-Width Linter
Hard FAIL (exit code 1) on ANY violation:
  1. Contiguous 1-based indexing & monotonic timestamps (end > start, zero overlap, non-empty text)
  2. Cross-locale cut-point drift against master track (default <= 80 ms) & cue count parity
  3. Locale-aware reading speed ceiling (CPS: <= 18.0 chars/s Latin, <= 9.0 chars/s CJK)
  4. Rendered 1080px vertical safe-width budget (<= 900px equivalent line width)
Usage:
  python3 scripts/lint_subtitles.py --master examples/subtitles/EN.srt \
    examples/subtitles/zh-TW.srt examples/subtitles/JA.srt examples/subtitles/KO.srt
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
    if not raw:
        return [], ["Empty SRT file"]
    blocks = re.split(r"\n\s*\n", raw)
    cues = []
    errors = []
    prev_end = -1
    for expected_idx, block in enumerate(blocks, start=1):
        lines = [ln.rstrip("\r") for ln in block.splitlines() if ln.strip()]
        if len(lines) < 3:
            errors.append(f"Cue #{expected_idx}: malformed or empty text block (< 3 lines)")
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
        text_lines = [ln.strip() for ln in lines[2:] if ln.strip()]
        if not text_lines:
            errors.append(f"Cue #{idx}: empty subtitle copy")
            continue
        cues.append({"idx": idx, "start": start_ms, "end": end_ms, "lines": text_lines})
    return cues, errors


def lint_track(path: str, master_cues=None, max_drift_ms: int = 80, max_px: float = 900.0,
               latin_cps_max: float = 18.0, cjk_cps_max: float = 9.0):
    cues, errors = parse_srt(path)
    metrics = []
    for cue in cues:
        dur_s = max(0.001, (cue["end"] - cue["start"]) / 1000.0)
        joined = "".join(cue["lines"])
        clean_chars = [c for c in joined if not c.isspace()]
        if not clean_chars:
            errors.append(f"Cue #{cue['idx']}: contains whitespace only")
            continue
        cjk_ratio = sum(1 for c in clean_chars if is_cjk_char(c)) / len(clean_chars)
        is_cjk = cjk_ratio > 0.30
        cps_limit = cjk_cps_max if is_cjk else latin_cps_max
        cps = len(clean_chars) / dur_s
        max_line_px = max(estimate_px_width(ln) for ln in cue["lines"])
        metrics.append((cue["idx"], cps, cps_limit, max_line_px))

        # Strict hard-fail on CPS exceedance (never pass over-speed subtitles!)
        if cps > cps_limit:
            errors.append(
                f"Cue #{cue['idx']}: reading speed {cps:.2f} chars/s exceeds hard ceiling {cps_limit:.1f} chars/s"
            )
        for li, ln in enumerate(cue["lines"], start=1):
            px = estimate_px_width(ln)
            if px > max_px:
                errors.append(
                    f"Cue #{cue['idx']} line {li}: estimated width {px:.0f}px exceeds 9:16 safe budget {max_px:.0f}px"
                )

    if master_cues is not None:
        if len(cues) != len(master_cues):
            errors.append(
                f"Cue count mismatch ({len(cues)}) vs master ({len(master_cues)})"
            )
        else:
            for c, mc in zip(cues, master_cues):
                ds = abs(c["start"] - mc["start"])
                de = abs(c["end"] - mc["end"])
                if ds > max_drift_ms or de > max_drift_ms:
                    errors.append(
                        f"Cue #{c['idx']}: cut-point drift vs master (start Δ={ds}ms, end Δ={de}ms > {max_drift_ms}ms)"
                    )
    return cues, errors, metrics


def main():
    ap = argparse.ArgumentParser(description="Strict multi-locale 9:16 SRT & CPS linter")
    ap.add_argument("--master", required=True, help="Master timeline SRT path")
    ap.add_argument("tracks", nargs="*", help="Localized SRT tracks to compare")
    ap.add_argument("--max-drift-ms", type=int, default=80)
    ap.add_argument("--max-px", type=float, default=900.0)
    ap.add_argument("--latin-cps", type=float, default=18.0)
    ap.add_argument("--cjk-cps", type=float, default=9.0)
    args = ap.parse_args()

    master_cues, m_err, m_met = lint_track(
        args.master, max_px=args.max_px, latin_cps_max=args.latin_cps, cjk_cps_max=args.cjk_cps
    )
    total_errors = len(m_err)
    max_cps_m = max((x[1] for x in m_met), default=0.0)
    print(f"[MASTER] {os.path.basename(args.master)}: {len(master_cues)} cues | max CPS {max_cps_m:.2f} | {len(m_err)} errors")
    for e in m_err:
        print(f"  FAIL: {e}")

    for tr in args.tracks:
        cues, errs, met = lint_track(
            tr, master_cues, args.max_drift_ms, args.max_px, args.latin_cps, args.cjk_cps
        )
        total_errors += len(errs)
        max_cps = max((x[1] for x in met), default=0.0)
        print(f"[LOCALE] {os.path.basename(tr)}: {len(cues)} cues | max CPS {max_cps:.2f} | {len(errs)} errors")
        for e in errs:
            print(f"  FAIL: {e}")

    if total_errors > 0:
        print(f"RESULT: BLOCKED ({total_errors} hard subtitle violation(s) detected)", file=sys.stderr)
        sys.exit(1)
    print("RESULT: PASS (0 errors — all subtitle timelines, CPS reading speeds, and 9:16 safe widths verified)")


if __name__ == "__main__":
    main()
