#!/usr/bin/env python3
"""Polyglot fixture — Python side. Greets a list of names in a chosen language."""
import sys
from dataclasses import dataclass


@dataclass
class Greeting:
    """A polite greeting with a name."""

    name: str
    language: str = "en"

    def render(self) -> str:
        salutations = {
            "en": "Hello",
            "es": "Hola",
            "fr": "Bonjour",
            "de": "Guten Tag",
            "it": "Ciao",
        }
        salutation = salutations.get(self.language, "Hello")
        return f"{salutation}, {self.name}!"


def greet_many(names: list[str], language: str = "en") -> list[str]:
    """Greet a list of names in the chosen language."""
    return [Greeting(name=n, language=language).render() for n in names]


def main(argv: list[str]) -> int:
    if not argv:
        print("usage: main.py <name> [<name>...]", file=sys.stderr)
        return 64
    greetings = greet_many(argv)
    for g in greetings:
        print(g)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
