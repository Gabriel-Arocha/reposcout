# Implementation Plan: reposcout — Repository Briefing Skill

**Branch**: `001-reposcout` | **Date**: 2026-05-29 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/001-reposcout/spec.md`

## Summary

reposcout is a Claude Code skill that reads an unfamiliar code repository and writes a single concise `REPOSCOUT.md` briefing to the repo's root. The briefing has six fixed sections (Elevator, Stack & how to run it, Architecture map, Landmines, If you had to change X, Open questions for the previous team) and is produced in six narrated passes (inventory, map, hunt, trace, question, write). The implementation has two parts: (a) a Claude Code skill (`SKILL.md`) that instructs the model how to execute the passes and enforce the constitution's principles, and (b) a small read-only Bash helper (`inventory.sh`) that produces a fast structural overview of the repository so the skill does not have to walk every file on large repos. Distribution is a single folder copied into `~/.claude/skills/`; the install is intended for a non-technical teammate to complete in under 90 seconds without author help.

## Technical Context

**Language/Version**: Markdown for `SKILL.md` (Claude Code skill format, no version constraint). Bash 3.2+ for `inventory.sh` (3.2 is macOS-default; targeting it avoids forcing users to install a newer bash).

**Primary Dependencies**:
- Claude Code (host runtime; reads `SKILL.md` from `~/.claude/skills/`)
- `git` (used read-only by the skill for `git log` / `git blame` / `git rev-parse` to inform Open Questions and capture commit SHA; assumed installed because the README's install step starts with `git clone`)
- POSIX coreutils (`find`, `wc`, `grep`, `head`, `sort`, `uniq`) for `inventory.sh`

**Storage**: None. The skill is invocation-driven; no persistent state across runs. The single output artifact is `REPOSCOUT.md` at the analysed repository's root.

**Testing**:
- `bats-core` (Bash Automated Testing System) for `inventory.sh` unit tests
- Integration suite: 5 publicly-cloned repositories spanning different stacks (Python web framework, TypeScript application, Go CLI tool, Rust library, polyglot monorepo) per SC-005. Each integration run asserts:
  - All six required sections are produced.
  - Every cited file path / module name / symbol resolves on disk at the captured commit (FR-004, SC-002).
  - Open Questions section has ≥ 3 substantive items per the code-can't-answer rule (FR-006).
  - No FR-014 filler phrases are present.
  - FR-019 secret-skip patterns are honoured (no `.env` contents leaked into REPOSCOUT.md).

**Target Platform**:
- macOS (native Bash 3.2)
- Linux (native Bash)
- Windows (Bash via Git Bash, which ships with Git for Windows — assumed present because the user already ran `git clone` during install)

**Project Type**: Claude Code skill (custom — does not match plan-template's web / mobile / library defaults). Uses a single-tree project structure adapted for skill packaging.

**Performance Goals**:
- End-to-end "scout this repo" → `REPOSCOUT.md` written: < 5 minutes on a repo with < 50,000 LOC (per SC-006).
- `inventory.sh`: < 2 seconds on repos with < 10,000 files; < 10 seconds on repos with < 100,000 files. Above these, the skill samples per FR-012 and inventory.sh sets `sampled: true` in its output JSON.

**Constraints**:
- Read-only on target repo (Constitution principles I and V). Skill writes exactly one file (`REPOSCOUT.md`).
- No toolchain install required for end users (FR-015). Bash + Git is the entire dependency surface; both are assumed already present on any machine where the user runs Claude Code.
- ≥ 3 substantive Open Questions per run (FR-006); failed runs are re-attempted by the skill, not shipped as completed.
- All cited references must resolve on disk (FR-004, SC-002); the skill performs a verify-before-emit check during Pass 6 (write).
- Secret-pattern files (FR-019) are never read into model context; their existence is surfaced via Open Questions.

**Scale/Scope**:
- Target repositories range from ~1k LOC (a small library) up to ~10M LOC (legacy enterprise modernisation engagements). Above the 10k-files / 1M-LOC threshold the skill samples and states fidelity in the Elevator section.
- Distribution scale: each Accenture engagement team is the primary install base (tens of users per team). Public OSS distribution via GitHub is open-ended.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Implementation Approach | Pass? |
|---|---|---|
| **I. Read-Only** | Skill issues only Read / Glob / Grep tool calls plus exactly one Write for `REPOSCOUT.md`. `inventory.sh` performs no writes. Git operations are limited to read-only sub-commands (`git log`, `git blame`, `git rev-parse`, `git remote get-url`, `git branch --show-current`). `SKILL.md` prohibits checkout / commit / push / fetch / pull / rebase at the instruction level. | ✅ |
| **II. Every Claim Cites Real Files** | Pass 6 (write) in `SKILL.md` enforces a "verify before emit" step — each cited path, module name, or symbol is checked via Read or Glob before going into `REPOSCOUT.md`. Passes 3 (hunt) and 5 (question) similarly require concrete citations attached to each landmine or question. | ✅ |
| **III. Uncertainty Over Bluffing** | `SKILL.md` Pass 5 ("question") is a dedicated pass to generate Open Questions; ≥ 3 substantive items required before write. The "code-can't-answer" rule (Clarifications Q1, FR-006) is operationalised: each candidate question is gated by "can this be answered by reading the code?" — if yes, it is rejected and re-generated. | ✅ |
| **IV. Six Visible Passes** | `SKILL.md` mandates the model emit `Pass N/6: <verb>...` text before each pass begins. The six verbs are fixed (inventory, map, hunt, trace, question, write) and ordered. | ✅ |
| **V. Respect Git History & Branching** | Same read-only enforcement as Principle I, applied to git. `SKILL.md` describes detection of branching model (gitflow / trunk-based / release-train / etc.) as observation only; suggestions to change the branching model are explicitly forbidden. | ✅ |
| **VI. Fix the Skill, Never the Output** | All quality improvements land in `SKILL.md` (single source). No output post-processing pipeline. `README.md` documents this rule for contributors. | ✅ |

**Verdict**: All six principles pass. No Complexity Tracking entries required.

## Project Structure

### Documentation (this feature)

```text
specs/001-reposcout/
├── plan.md                # This file (/speckit-plan output)
├── research.md            # Phase 0 output (/speckit-plan)
├── data-model.md          # Phase 1 output (/speckit-plan)
├── quickstart.md          # Phase 1 output (/speckit-plan)
├── contracts/             # Phase 1 output (/speckit-plan)
│   ├── inventory-sh-contract.md
│   └── reposcout-md-format.md
├── checklists/
│   └── requirements.md    # (existing — produced by /speckit-specify)
├── spec.md                # (existing — produced by /speckit-specify, refined by /speckit-clarify)
└── tasks.md               # Phase 2 output (/speckit-tasks — NOT created by /speckit-plan)
```

### Source Code (repository root)

```text
reposcout/                          # this repository
├── SKILL.md                        # The skill itself (the deliverable)
├── inventory.sh                    # Bash helper for fast structural overview
├── README.md                       # 90-second install + first-run for end users
├── LICENSE                         # MIT
├── CLAUDE.md                       # Spec-kit context pointer (updated by /speckit-plan)
├── .gitignore                      # excludes the training brief HTML
│
├── examples/                       # Runnable demonstration outputs
│   └── fastapi-REPOSCOUT.md        # Generated REPOSCOUT.md on tiangolo/fastapi
│
├── tests/                          # Test surface
│   ├── inventory.bats              # Unit tests for inventory.sh (bats-core)
│   ├── helpers/
│   │   └── bats-helpers.bash       # Shared test utilities
│   └── fixtures/                   # Tiny synthetic repos for predictable assertions
│       ├── empty-dir/
│       ├── single-python/
│       ├── polyglot-ts-py/
│       └── monorepo/
│
├── .specify/                       # spec-kit scaffold (committed to demonstrate the workflow)
├── .claude/                        # Claude Code project config (settings.local.json, speckit skills)
└── specs/                          # spec-kit feature artifacts (committed to demonstrate the workflow)
    └── 001-reposcout/              # this feature's artifacts (see Documentation above)
```

**Structure Decision**: Single-tree, skill-shaped project. The plan-template's web / mobile / library multi-tree options do not apply — reposcout's shippable artifact is the skill folder itself (`SKILL.md` + `inventory.sh` + `README.md` + `LICENSE` + `examples/` + `tests/`). The `.specify/` and `specs/` directories are committed alongside the skill on purpose, not as scaffolding to clean up later: they are the demo's visible evidence that spec-kit drove the build.

## Complexity Tracking

> No Constitution Check violations detected. This section intentionally left empty.

| Violation | Why Needed | Simpler Alternative Rejected Because |
|---|---|---|
| _(none)_ | _(none)_ | _(none)_ |
