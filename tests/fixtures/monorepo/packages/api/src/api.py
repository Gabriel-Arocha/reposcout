"""Monorepo fixture — API sub-project."""


def serve() -> str:
    return "api serving"


if __name__ == "__main__":
    print(serve())
