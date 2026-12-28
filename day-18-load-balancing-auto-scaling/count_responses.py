#!/usr/bin/env python3
"""Standard-library response counter for Day 18 ALB distribution probes."""

import argparse
from collections import Counter
import sys


def count_lines(lines: list[str]) -> dict[str, int]:
    counts: Counter[str] = Counter()
    for line in lines:
        s = line.strip()
        if s:
            counts[s] += 1
    return dict(counts)


def run_self_test() -> int:
    sample = ["i-aaa us-east-1a", "i-bbb us-east-1b", "i-aaa us-east-1a"]
    res = count_lines(sample)
    assert res == {"i-aaa us-east-1a": 2, "i-bbb us-east-1b": 1}
    print("PASS count_responses.py self-test")
    return 0


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--self-test", action="store_true")
    args = p.parse_args()
    if args.self_test:
        return run_self_test()
    counts = count_lines(sys.stdin.read().splitlines())
    for k, v in sorted(counts.items()):
        print(f"{k}: {v}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
