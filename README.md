# reposcout

**A Claude Code skill that scouts an unfamiliar codebase and writes you a briefing in five minutes.**

You inherit a repository you didn't write — new client engagement, oncall covering an unfamiliar service, day one at a new job. The first three days are usually spent answering the same orientation questions: what is this, how do I run it, what will hurt me, what should I ask the people who wrote it. reposcout compresses that to minutes.

Point Claude Code at the repo, say `scout this repo`, and you get a single `REPOSCOUT.md` file at the repo's root with six fixed sections: what the codebase is, how to run it, the modules that matter, the landmines that bite in week one, three realistic change scenarios, and — most importantly — a list of questions the code itself cannot answer.

---

## Install (90 seconds, no toolchain)

You only need **Claude Code** and **git**. Both are already installed if you've ever cloned anything with Claude Code.

### Step 1 — Clone this repo

```bash
git clone https://github.com/garocha/reposcout.git
```

### Step 2 — Copy the folder into your Claude Code skills directory

The Claude Code skills directory lives at `~/.claude/skills/` on macOS and Linux, and `%USERPROFILE%\.claude\skills\` on Windows.

**macOS / Linux:**

```bash
mkdir -p ~/.claude/skills
cp -R reposcout ~/.claude/skills/reposcout
```

**Windows (PowerShell):**

```powershell
New-Item -ItemType Directory -Force -Path "$env:USERPROFILE\.claude\skills" | Out-Null
Copy-Item -Recurse reposcout "$env:USERPROFILE\.claude\skills\reposcout"
```

### Step 3 — Restart Claude Code

Quit and reopen Claude Code so it discovers the new skill.

**Done. You're ready to use it.**

---

## First run

1. Open any code repository in Claude Code (or `cd` into one in a terminal where Claude Code is running).
2. Say to Claude: **`scout this repo`**.
   - Variants that also work: `what does this codebase do`, `help me understand this repo`, `I just inherited this code`, `give me a tour of this codebase`.
3. Watch six narrated passes — Claude announces each one (`Pass 1/6: taking inventory...`, `Pass 2/6: mapping the architecture...`, etc.). You can interrupt any pass that's going off-track.
4. When the run finishes, open `REPOSCOUT.md` at the root of the repo you just scouted.

That's the whole experience. No flags, no config files, no environment variables.

---

## What you'll find in REPOSCOUT.md

Six sections, every one citing real files from your repo:

1. **Elevator** — one paragraph: what this codebase actually is, what it builds itself, what it leans on dependencies for.
2. **Stack & how to run it** — languages, key dependencies, entry point, and the actual commands to run and test it.
3. **Architecture map** — the 5–10 modules that matter (with one line each on what they do), what's conspicuously absent, and a Mermaid diagram of how they connect.
4. **Landmines** — the specific things that will quietly hurt you in week one. Each entry names a real file or symbol and the concrete way it bites.
5. **If you had to change X, you'd touch…** — three realistic change scenarios, each with the files you'd edit in order and where the tests live.
6. **Open questions for the previous team** — questions the code *cannot* answer (intent, history, why a choice was made), phrased for a handover conversation. **This section is the point of the skill.** It's where reposcout surfaces what it doesn't know instead of bluffing.

---

## What reposcout will NOT do

- **Will not modify your repo.** The only file it writes is `REPOSCOUT.md` at the repo root.
- **Will not run mutating git commands.** No checkout, commit, fetch, pull, push, rebase, branch creation, or stash on the target.
- **Will not read potentially-sensitive files** matching common secret patterns: `.env`, anything under `secrets/`, `*.pem`, `*.key`, credentials, SSH private keys. Their contents are never sent to the model. Their existence is surfaced in Open Questions instead. Safe variants like `.env.example` remain readable.
- **Will not suggest a different git branching model** than the one your repo already uses.
- **Will not invent files or symbols.** Every reference is verified against the on-disk state before going into REPOSCOUT.md.

---

## Example output

See [`examples/fastapi-REPOSCOUT.md`](examples/fastapi-REPOSCOUT.md) for a real briefing reposcout produced on the FastAPI codebase. That's exactly what you'll get on your own repos.

---

## Troubleshooting

- **"Claude doesn't seem to find the skill."** Restart Claude Code. The skills directory is scanned at startup.
- **"It says my directory is not a code repository."** That's the skill being honest — no recognised manifest or source file was found. Point it at a directory with a `package.json`, `pyproject.toml`, `Cargo.toml`, `go.mod`, `pom.xml`, etc.
- **"The Open Questions section feels thin (< 3 items)."** That's a bug the skill itself catches; it should re-attempt automatically. If a thin section still ships, please file an issue with the repo URL it was scouted on.
- **"Bash is missing on my Windows machine."** Install [Git for Windows](https://gitforwindows.org/) — it ships with Git Bash, which is what reposcout's helper uses. If you've already used `git clone` on Windows, you already have it.
- **"It's sampling more than I expected on a huge repo."** The Elevator section states the sampling rate (e.g., `Analysis sampled ~12% of files`). For repos over 10,000 files or 1M LOC, reposcout samples by design rather than refusing — but if it feels too aggressive on a small repo, that's a bug.

---

## Smoke test after install

`cd` into the reposcout repo itself and say `scout this repo`. You'll get a `REPOSCOUT.md` of reposcout. Meta, but a useful one-line check that everything's wired up correctly.

---

## Why this exists

Most "AI explains your codebase" tools polish over uncertainty into plausible prose. The polish reads fine until someone tries to act on it. reposcout is designed around that failure mode:

- **Every claim cites a real file.** If the skill can't verify the claim against disk, the claim doesn't go in.
- **Open Questions is the differentiator.** ≥ 3 substantive questions per run, gated by a "code-can't-answer" rule. Those questions are where you take the handover conversation.
- **Six narrated passes.** You watch the work and interrupt one that's going wrong. Silent multi-step generation is how confident bluffing hides.
- **Read-only.** The skill never modifies the repo it's analysing.

These are written down as principles in [`.specify/memory/constitution.md`](.specify/memory/constitution.md). The spec, plan, and tasks that drove the build are under [`specs/001-reposcout/`](specs/001-reposcout/) — `git log` tells the story.

---

## License

MIT. See [`LICENSE`](LICENSE).
