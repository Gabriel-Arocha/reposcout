# Contract: inventory.sh

**Branch**: 001-reposcout
**Date**: 2026-05-29
**Surface**: Internal (the skill calls `inventory.sh`; end users do not). Documented as a contract because the skill's behaviour depends on a stable output schema.

## Purpose

Produce a fast structural overview of a target repository so the skill does not have to walk every file via Claude Code's Read / Glob tools. `inventory.sh` is strictly read-only and emits a single JSON document on stdout.

## Invocation

```bash
./inventory.sh <target-repo-path>
```

- Positional argument 1: absolute or relative path to the target repository root. **Required.**
- No flags. No environment variables in v1.

## Output (JSON, on stdout)

The script emits a single JSON document. The JSON is pretty-printed for human readability when stdout is a TTY and compact when piped (the skill consumes it via pipe).

```json
{
  "schema_version": 1,
  "target_path": "/abs/path/to/repo",
  "git": {
    "is_git_repo": true,
    "remote_url": "git@github.com:org/name.git",
    "commit_sha": "abc123def456...",
    "current_branch": "main",
    "branching_model_hint": "trunk-based",
    "recent_files": ["src/foo.py", "src/bar.py", "..."]
  },
  "languages": [
    {"name": "Python", "percent": 78.2, "line_count": 12450},
    {"name": "TypeScript", "percent": 18.1, "line_count": 2880},
    {"name": "Shell", "percent": 3.7, "line_count": 580}
  ],
  "manifests": [
    "pyproject.toml",
    "package.json",
    "Cargo.toml"
  ],
  "entry_point_candidates": [
    "src/cli.py",
    "src/main.ts",
    "bin/run"
  ],
  "todo_count": 47,
  "fixme_count": 12,
  "total_files": 832,
  "total_loc": 15910,
  "sub_projects": [
    {"path": "packages/api", "name": "api", "last_modified": "2026-05-19T10:22:14Z"},
    {"path": "packages/web", "name": "web", "last_modified": "2026-04-02T15:08:01Z"}
  ],
  "skipped_secret_files": [
    ".env",
    "secrets/prod.pem"
  ],
  "sampled": false,
  "sampling_rate": null
}
```

### Field invariants

- `schema_version` MUST be present and an integer. Breaking schema changes require incrementing it.
- `total_files` excludes everything in `skipped_secret_files`.
- `skipped_secret_files` lists **relative paths only** — contents are NEVER included in the JSON.
- `git.is_git_repo: false` → all other `git.*` fields are `null`.
- `git.recent_files` is at most 200 entries, ordered by most-recently-modified first.
- `sampled: true` iff the helper sampled rather than reading exhaustively; `sampling_rate` is non-null in that case (a float in 0..100 representing percent of files included).
- `entry_point_candidates` is at most 10 entries; heuristically identified (e.g., `main.*`, `cli.*`, `__main__.py`, `bin/*`, files at the root of `cmd/`).
- `languages` includes only languages with ≥ 1% share by line count.
- `sub_projects` is empty for non-monorepo repositories.
- `branching_model_hint` is one of: `gitflow`, `trunk-based`, `release-train`, `feature-branch`, `unknown`. Heuristically inferred from branch names; never asserted with confidence (rendered as a hint in REPOSCOUT.md, not a verdict).

## Error contract

- **Exit code 0** on success.
- **Exit code non-zero** on failure; a human-readable error message on stderr.
- Errors do NOT emit malformed JSON on stdout — on error, stdout is empty.

Failure modes:

| Exit | Stderr message | Cause |
|---|---|---|
| 2 | `target path does not exist: <path>` | First positional arg points nowhere |
| 3 | `target path is not readable: <path>` | Permission denied on the target |
| 4 | `bash 3.2 or later required (found <version>)` | Old bash on macOS pre-Catalina equivalents |
| 5 | `target path is not a directory: <path>` | First positional arg points at a file |
| 64 | `usage: ./inventory.sh <target-repo-path>` | Missing positional arg |

## Performance contract

- **< 2 seconds** on repos with < 10,000 files (non-sampled mode).
- **< 10 seconds** on repos with < 100,000 files (sampled mode kicks in around 10k files / 1M LOC).
- **> 100,000 files**: aggressive sampling; runtime stays under ~30 seconds by reducing the analysed file budget.

These targets are measured wall-clock on a 2020-era developer laptop (M1 MacBook Air or equivalent). CI machines and remote dev environments may be slower.

## Side effects

**None.** `inventory.sh` is strictly read-only:

- Does not write any file.
- Does not modify the target repo.
- Does not execute mutating git operations. Only these git sub-commands are used: `git log --name-only`, `git rev-parse HEAD`, `git remote get-url`, `git branch --show-current`, `git branch --list`.

## Versioning

Schema changes follow semantic versioning of `schema_version`:
- **MAJOR** (breaking) — incompatible field removals or type changes.
- **MINOR** — new fields with sensible defaults.
- **PATCH** — internal corrections that don't affect the schema.

The skill version-pins to a supported `schema_version` range. If `inventory.sh` returns a higher version, the skill warns the user that the helper is newer than expected but still attempts to consume it.
