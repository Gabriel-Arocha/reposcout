# Quickstart: reposcout

**Branch**: 001-reposcout
**Date**: 2026-05-29
**Purpose**: Preview of the end-user install + first-run experience. This document validates that User Story 2 (non-technical teammate, 90-second install, no author help) is genuinely achievable. The published README will be derived directly from this quickstart.

## Prerequisites (the user already has these)

- **Claude Code installed and working** — any surface (CLI, IDE extension, web).
- **`git` installed** — anyone with Claude Code who has ever cloned a repo has this.

That is the entire prerequisite list. No Bash to install separately (it ships with Git on Windows via Git Bash, and is native on macOS and Linux). No Python, Node, PowerShell, package manager, or build toolchain.

## Install (target: < 90 seconds, no author help required)

### Step 1 — Clone reposcout

```bash
git clone https://github.com/<your-handle>/reposcout.git
```

### Step 2 — Copy the skill folder into your Claude Code skills directory

The Claude Code skills directory is at `~/.claude/skills/` on macOS and Linux, and `%USERPROFILE%\.claude\skills\` on Windows.

```bash
# macOS / Linux
cp -R reposcout ~/.claude/skills/reposcout

# Windows (PowerShell)
Copy-Item -Recurse reposcout "$env:USERPROFILE\.claude\skills\reposcout"
```

(If the `~/.claude/skills/` folder does not exist yet, create it first. Claude Code will pick up the new skill automatically the next time it starts.)

### Step 3 — Restart Claude Code

Quit and reopen Claude Code so it discovers the new skill.

**That is the entire install. You are ready to use it.**

## First run (target: < 5 additional minutes from install to a useful briefing)

1. Open any code repository on your machine in Claude Code (or `cd` into it from a terminal where Claude Code is running).
2. Say to Claude: **"scout this repo"** (or any of the variants: "what does this codebase do", "help me understand this repo", "I just inherited this code", "give me a tour of this codebase").
3. Watch six narrated passes go by — Claude will announce each one ("Pass 1/6: taking inventory…", "Pass 2/6: mapping the architecture…", etc.). You can interrupt any pass that is going off-track.
4. When the run finishes, a file called `REPOSCOUT.md` will be at the root of the repo you just scouted. Open it.

That is the whole experience. No setup, no configuration file, no flags.

## What you will see in REPOSCOUT.md

Six sections, every one cites real files from your repo:

1. **Elevator** — one paragraph in plain English: what this codebase actually is, what it builds itself, what it leans on dependencies for.
2. **Stack & how to run it** — languages, key dependencies, entry point, and the commands to actually run and test the thing.
3. **Architecture map** — the 5–10 modules that matter (with one line each on what they do and why you'd open them), what's conspicuously absent, and a Mermaid diagram of how they connect.
4. **Landmines** — the specific things that will quietly hurt you in week one. Each entry names a real file or symbol and the concrete way it bites.
5. **If you had to change X, you'd touch…** — three realistic change scenarios, each listing the files you would edit and where the tests for that path live.
6. **Open questions for the previous team** — the things the code itself *cannot* tell you (intent, history, why a choice was made over an obvious alternative), phrased for a handover conversation. This section is the load-bearing guardrail: it is where the skill surfaces what it does not know instead of bluffing confidence.

## What reposcout will not do

- **Will not modify your repo.** The only file it writes is `REPOSCOUT.md` at the repo root.
- **Will not run mutating git commands.** No checkout, commit, fetch, pull, push, rebase, branch creation, or stash on the target repo.
- **Will not read secret-pattern files** (`.env`, `secrets/`, `*.pem`, `*.key`, `credentials.*`, `service-account*.json`, SSH private keys). Their contents are never sent to the model; their existence is surfaced in the Open Questions section so the briefing acknowledges them.
- **Will not suggest you adopt a different git branching model** than the one your repo already uses.
- **Will not invent files or symbols** that aren't actually in your repo. Every reference is verified against the on-disk state before it goes into REPOSCOUT.md.

## Troubleshooting

- **"Claude does not seem to find the skill."** Restart Claude Code. The skills directory is scanned at startup.
- **"It says my directory is not a code repository."** That is the skill being honest — no recognised manifest or source file was found. Point it at a directory that has a `package.json` / `pyproject.toml` / `Cargo.toml` / `go.mod` / `pom.xml` / etc.
- **"The Open Questions section feels thin."** That is a known failure mode the skill itself catches; it should re-attempt automatically. If a thin section still ships, that is a bug — please file an issue.
- **"It is sampling more than I expected."** The Elevator section will state the sampling rate (e.g., "Analysis sampled ~12% of files"). For repos over 10k files or 1M LOC the skill samples by design — it does not refuse the run. If sampling feels too aggressive on a medium-sized repo, that is a bug.

## Sanity check after install

`cd` into the reposcout repository itself and run "scout this repo". You will get a `REPOSCOUT.md` of reposcout. Meta, but a useful smoke test that everything is wired up correctly.

## Verifying the 90-second claim yourself

The published verification protocol for User Story 2 / SC-003:
1. Find a colleague with Claude Code installed and no prior knowledge of reposcout.
2. Send them only the GitHub link.
3. Time them from click to "REPOSCOUT.md visible on screen for a repo of their choice."
4. The clock target: under 90 seconds for install, under 5 additional minutes for the first briefing.

If either target is missed, the README needs to be sharpened — never the colleague blamed.
