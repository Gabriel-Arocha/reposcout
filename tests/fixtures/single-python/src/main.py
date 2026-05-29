#!/usr/bin/env python3
"""Tiny CLI for the single-python fixture."""
import sys


def main() -> int:
    print(f"hello from fixture-py, args={sys.argv[1:]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
