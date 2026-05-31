#!/usr/bin/env bash
# inventory.sh — Read-only structural inventory of a code repository.
#
# Emits a single JSON document on stdout describing the target repository:
# detected languages (with percent share + line counts), recognised manifest
# files, entry-point candidates, sub-projects, git state, recent files,
# TODO/FIXME tallies, and an explicit list of secret-pattern files whose
# CONTENTS WERE NEVER READ.
#
# Contract: specs/001-reposcout/contracts/inventory-sh-contract.md
# Constraint: read-only (Constitution Principle I + V). Never writes to the
# target. Never executes mutating git operations.
#
# Usage:
#   ./inventory.sh <target-repo-path>
#
# Exit codes:
#   0   success
#   2   target path does not exist
#   3   target path is not readable
#   4   bash version below 3.2
#   5   target path is not a directory
#   64  usage (missing or empty argument)

set -uo pipefail
# Note: -e is NOT set so we can handle errors explicitly per the exit-code
# contract (e.g., distinguish "file unreadable" from "permission denied").

readonly SCHEMA_VERSION=1

# ----------------------------------------------------------------------------
# Bash version gate
# ----------------------------------------------------------------------------

_bash_major="${BASH_VERSINFO[0]:-0}"
_bash_minor="${BASH_VERSINFO[1]:-0}"
if [ "$_bash_major" -lt 3 ] || { [ "$_bash_major" -eq 3 ] && [ "$_bash_minor" -lt 2 ]; }; then
  echo "bash 3.2 or later required (found ${BASH_VERSION})" >&2
  exit 4
fi

# ----------------------------------------------------------------------------
# Argument parsing
# ----------------------------------------------------------------------------

if [ "$#" -lt 1 ] || [ -z "${1:-}" ]; then
  echo "usage: ./inventory.sh <target-repo-path>" >&2
  exit 64
fi

TARGET="$1"

if [ ! -e "$TARGET" ]; then
  echo "target path does not exist: $TARGET" >&2
  exit 2
fi
if [ ! -d "$TARGET" ]; then
  echo "target path is not a directory: $TARGET" >&2
  exit 5
fi
if [ ! -r "$TARGET" ]; then
  echo "target path is not readable: $TARGET" >&2
  exit 3
fi

# Resolve to absolute path (cd-and-pwd is portable; readlink -f is not).
TARGET_ABS="$(cd "$TARGET" && pwd)"

# ----------------------------------------------------------------------------
# Pattern tables (kept here for easy editing)
# ----------------------------------------------------------------------------

# Language detection by extension. Entries are "ext:Language".
LANG_EXTENSIONS=(
  "py:Python" "ts:TypeScript" "tsx:TypeScript"
  "js:JavaScript" "jsx:JavaScript" "mjs:JavaScript" "cjs:JavaScript"
  "go:Go" "rs:Rust" "java:Java" "kt:Kotlin" "scala:Scala"
  "cs:C#" "fs:F#" "vb:VisualBasic"
  "c:C" "h:C" "cpp:C++" "cc:C++" "cxx:C++" "hpp:C++"
  "rb:Ruby" "php:PHP" "swift:Swift" "m:ObjectiveC"
  "html:HTML" "css:CSS" "scss:CSS" "less:CSS"
  "sql:SQL" "sh:Shell" "bash:Shell" "zsh:Shell" "ps1:PowerShell"
  "dart:Dart" "lua:Lua" "ex:Elixir" "exs:Elixir" "erl:Erlang"
  "hs:Haskell" "ml:OCaml" "clj:Clojure"
)
# Config / data formats are intentionally NOT in LANG_EXTENSIONS — counting
# them as "languages" pollutes the percentage breakdown for any project that
# has a normal amount of YAML/JSON/TOML alongside its real source code.
# They are still recognised as files (total_files counts them); they're
# just not weighted into the "primary languages" of the repo.

# Recognised project manifests (at any depth, subject to MANIFEST_MAX_DEPTH).
MANIFEST_NAMES=(
  "package.json" "pyproject.toml" "setup.py" "setup.cfg"
  "requirements.txt" "Pipfile" "poetry.lock"
  "Cargo.toml" "go.mod" "pom.xml" "build.gradle" "build.gradle.kts"
  "Gemfile" "composer.json" "Package.swift" "pubspec.yaml"
  "Makefile" "CMakeLists.txt" "rebar.config" "mix.exs"
)
MANIFEST_MAX_DEPTH=4

# Files matched against these get added to skipped_secret_files; their
# CONTENTS ARE NEVER READ by this script.
SECRET_EXACT_NAMES=(
  ".env"
  "id_rsa" "id_dsa" "id_ecdsa" "id_ed25519"
  "credentials.json" "credentials.yml" "credentials.yaml"
  "aws-credentials"
)
SAFE_ENV_VARIANTS=(
  ".env.example" ".env.sample" ".env.template"
  ".env.local.example" ".env.dist" ".env.defaults"
)
SECRET_EXTENSIONS=( "pem" "key" "p12" "pfx" )
SECRET_PREFIXES=( "service-account" "gcp-key" )

# Directories whose contents we never inventory (output dirs, language
# caches). VCS metadata is also pruned.
PRUNE_DIRS=(
  ".git" ".hg" ".svn"
  "node_modules" ".venv" "venv" "__pycache__"
  "target" "dist" "build" ".gradle"
  ".idea" ".vscode" ".cache"
)

# ----------------------------------------------------------------------------
# Helpers
# ----------------------------------------------------------------------------

# JSON-escape a string. Handles backslash, double-quote, and control chars
# we're likely to see in paths. Filenames with literal newlines/tabs are
# rare; we conservatively replace them with their JSON escapes.
json_escape() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  # Tabs and newlines (rare in paths but possible):
  s="${s//$'\t'/\\t}"
  s="${s//$'\n'/\\n}"
  s="${s//$'\r'/\\r}"
  printf '%s' "$s"
}

# Return the language name for a basename, or empty string if unrecognised.
lang_for() {
  local basename="$1"
  local ext="${basename##*.}"
  [ "$ext" = "$basename" ] && return  # no extension
  local mapping
  for mapping in "${LANG_EXTENSIONS[@]}"; do
    if [ "$ext" = "${mapping%%:*}" ]; then
      printf '%s' "${mapping#*:}"
      return
    fi
  done
}

# Is this basename a recognised project manifest?
is_manifest_name() {
  local basename="$1"
  local m
  for m in "${MANIFEST_NAMES[@]}"; do
    [ "$basename" = "$m" ] && return 0
  done
  # .csproj / .fsproj are extension-based.
  case "$basename" in
    *.csproj|*.fsproj|*.vbproj) return 0 ;;
  esac
  return 1
}

# Is this relative path a likely entry-point candidate?
is_entry_point() {
  local relpath="$1"
  local basename
  basename="$(basename "$relpath")"
  case "$basename" in
    main.*|__main__.py|cli.py|cli.ts|cli.js|cli.go|cli.rs) return 0 ;;
  esac
  case "$relpath" in
    bin/*) return 0 ;;
    cmd/*/main.go) return 0 ;;
  esac
  return 1
}

# Should this file be skipped because it matches a secret pattern?
# CRITICAL: callers MUST check this BEFORE reading or grepping the file.
is_secret_file() {
  local relpath="$1"
  local basename
  basename="$(basename "$relpath")"

  # Allow-list safe .env variants first.
  local safe
  for safe in "${SAFE_ENV_VARIANTS[@]}"; do
    [ "$basename" = "$safe" ] && return 1
  done

  # Files under any "secrets/" or "secret/" directory.
  case "/$relpath" in
    */secrets/*|*/secret/*) return 0 ;;
  esac

  # Exact filename matches.
  local exact
  for exact in "${SECRET_EXACT_NAMES[@]}"; do
    [ "$basename" = "$exact" ] && return 0
  done

  # Extension matches (.pem .key .p12 .pfx).
  local ext="${basename##*.}"
  if [ "$ext" != "$basename" ]; then
    local sec
    for sec in "${SECRET_EXTENSIONS[@]}"; do
      [ "$ext" = "$sec" ] && return 0
    done
  fi

  # Suffix-style credential names.
  case "$basename" in
    *.credentials) return 0 ;;
  esac

  # Prefix-style cloud creds.
  local prefix
  for prefix in "${SECRET_PREFIXES[@]}"; do
    case "$basename" in
      "${prefix}"*) return 0 ;;
    esac
  done

  return 1
}

# Compute filesystem-mtime ISO 8601 of the most-recently-modified file
# inside a directory. Pure bash + stat (works on macOS and Linux/Git Bash).
dir_last_mtime_iso() {
  local dir="$1"
  local newest=0
  local f
  # Find the newest mtime via find -printf if available, else fallback loop.
  if newest=$(find "$dir" -type f -printf '%T@\n' 2>/dev/null | sort -nr | head -1); then
    :
  fi
  if [ -z "$newest" ] || [ "$newest" = "0" ]; then
    # Fallback: loop with stat. Slower but portable.
    while IFS= read -r f; do
      local t
      t=$(stat -c %Y "$f" 2>/dev/null || stat -f %m "$f" 2>/dev/null || echo 0)
      if [ "$(awk -v a="$t" -v b="$newest" 'BEGIN { print (a+0 > b+0) ? 1 : 0 }')" = "1" ]; then
        newest="$t"
      fi
    done < <(find "$dir" -type f 2>/dev/null)
  fi
  # Convert epoch (possibly float from find -printf) to ISO 8601.
  if [ -n "$newest" ] && [ "$newest" != "0" ]; then
    # Strip the fractional part if present.
    newest="${newest%.*}"
    # Linux date: date -d @epoch -Iseconds; macOS: date -r epoch -u +%FT%TZ
    if date -d "@$newest" -Iseconds >/dev/null 2>&1; then
      date -d "@$newest" -Iseconds
    else
      date -r "$newest" -u +"%Y-%m-%dT%H:%M:%SZ" 2>/dev/null || echo ""
    fi
  fi
}

# ----------------------------------------------------------------------------
# Walk the target and collect facts
# ----------------------------------------------------------------------------

# Build a find prune predicate dynamically from PRUNE_DIRS.
prune_args=()
for d in "${PRUNE_DIRS[@]}"; do
  prune_args+=( -name "$d" -o )
done
# Drop the trailing -o
unset 'prune_args[${#prune_args[@]}-1]'

# Use parallel arrays for language line counts (bash 3.2 has no associative
# arrays). LANG_NAMES_SEEN holds the language names in insertion order;
# LANG_LINES holds the parallel line-count totals (populated AFTER the walk
# via a batched xargs wc -l per language, because per-file wc forks are slow
# on Git Bash and dominate runtime on repos with thousands of files).
LANG_NAMES_SEEN=()
LANG_LINES=()

# Per-language path lists are written to a temp directory during the walk
# and consumed by `xargs cat | wc -l` after the walk. One file per language
# (filename = language name, contents = newline-separated absolute paths).
LANG_TMP_DIR="$(mktemp -d 2>/dev/null || echo "/tmp/inventory.$$")"
mkdir -p "$LANG_TMP_DIR"
_cleanup_lang_tmp() { rm -rf "$LANG_TMP_DIR"; }
trap _cleanup_lang_tmp EXIT

total_files=0
total_loc=0
manifests=()
entry_points=()
skipped_secrets=()

# Iterate files. Prune common output / VCS directories so we don't blow up
# on node_modules etc.
while IFS= read -r abs_path; do
  # Skip the prune dirs directly (find should have pruned them, but defensive).
  rel="${abs_path#"$TARGET_ABS"/}"

  # Secret check FIRST — contents never read.
  if is_secret_file "$rel"; then
    skipped_secrets+=("$rel")
    continue
  fi

  total_files=$(( total_files + 1 ))
  bn="$(basename "$rel")"

  # Manifest detection (with max-depth check).
  depth=$(awk -v p="$rel" 'BEGIN { n=0; for (i=1; i<=length(p); i++) if (substr(p,i,1)=="/") n++; print n }')
  if [ "$depth" -le "$MANIFEST_MAX_DEPTH" ] && is_manifest_name "$bn"; then
    manifests+=("$rel")
  fi

  # Entry-point detection (cap at 10).
  if [ "${#entry_points[@]}" -lt 10 ] && is_entry_point "$rel"; then
    entry_points+=("$rel")
  fi

  # Language detection — record the path for post-walk batched line count.
  # We do NOT call wc -l here because that's one fork per file; on repos
  # with thousands of source files (FastAPI: ~2000) that's the dominant
  # cost. Batched xargs wc -l after the walk is ~50-100x faster.
  lang="$(lang_for "$bn")"
  if [ -n "$lang" ] && [ -r "$abs_path" ]; then
    # Register the language on first sight.
    case " ${LANG_NAMES_SEEN[*]:-} " in
      *" $lang "*) ;;
      *) LANG_NAMES_SEEN+=("$lang") ;;
    esac
    # Append the absolute path to the per-language list file.
    printf '%s\n' "$abs_path" >> "$LANG_TMP_DIR/$lang"
  fi
done < <(find "$TARGET_ABS" \( "${prune_args[@]}" \) -prune -o -type f -print 2>/dev/null)

# Batched line counting per language. xargs runs cat in batches, all output
# concatenated into wc -l. One pass per language regardless of file count.
for lang in "${LANG_NAMES_SEEN[@]:-}"; do
  [ -z "$lang" ] && continue
  lc=0
  if [ -f "$LANG_TMP_DIR/$lang" ]; then
    lc=$(xargs cat < "$LANG_TMP_DIR/$lang" 2>/dev/null | wc -l)
    lc="${lc//[[:space:]]/}"
    lc="${lc:-0}"
  fi
  LANG_LINES+=("$lc")
  total_loc=$(( total_loc + lc ))
done

# ----------------------------------------------------------------------------
# Sub-project detection (monorepo)
# ----------------------------------------------------------------------------

sub_project_paths=()
sub_project_names=()
sub_project_mtimes=()

for m in "${manifests[@]}"; do
  case "$m" in
    */*)
      subdir="$(dirname "$m")"
      subdir="${subdir%/}"
      # Avoid duplicates if multiple manifests share a subdir.
      already=0
      for sp in "${sub_project_paths[@]}"; do
        [ "$sp" = "$subdir" ] && { already=1; break; }
      done
      [ "$already" = "1" ] && continue
      name="$(basename "$subdir")"
      lm=""
      if [ "${GIT_IS_REPO:-false}" = "true" ]; then
        lm="$(git -C "$TARGET_ABS" log -1 --format=%cI -- "$subdir" 2>/dev/null || true)"
      fi
      if [ -z "$lm" ]; then
        lm="$(dir_last_mtime_iso "$TARGET_ABS/$subdir")"
      fi
      sub_project_paths+=("$subdir")
      sub_project_names+=("$name")
      sub_project_mtimes+=("$lm")
      ;;
  esac
done

# ----------------------------------------------------------------------------
# Git detection (read-only operations only)
# ----------------------------------------------------------------------------

GIT_IS_REPO="false"
git_remote_url=""
git_commit_sha=""
git_branch=""
git_branching_hint=""
git_recent_files=()

if command -v git >/dev/null 2>&1; then
  _toplevel="$(git -C "$TARGET_ABS" rev-parse --show-toplevel 2>/dev/null || true)"
  if [ -n "$_toplevel" ]; then
    _toplevel_abs="$(cd "$_toplevel" && pwd 2>/dev/null || echo "$_toplevel")"
    if [ "$_toplevel_abs" = "$TARGET_ABS" ]; then
      GIT_IS_REPO="true"
    fi
  fi
fi

if [ "$GIT_IS_REPO" = "true" ]; then
  git_remote_url="$(git -C "$TARGET_ABS" remote get-url origin 2>/dev/null || true)"
  git_commit_sha="$(git -C "$TARGET_ABS" rev-parse HEAD 2>/dev/null || true)"
  git_branch="$(git -C "$TARGET_ABS" branch --show-current 2>/dev/null || true)"

  # Branching model hint (heuristic).
  if git -C "$TARGET_ABS" show-ref --verify --quiet refs/heads/develop 2>/dev/null; then
    git_branching_hint="gitflow"
  elif git -C "$TARGET_ABS" for-each-ref --format='%(refname:short)' refs/heads/release/ 2>/dev/null | head -1 | grep -q release/; then
    git_branching_hint="release-train"
  elif git -C "$TARGET_ABS" for-each-ref --format='%(refname:short)' refs/heads/feature/ 2>/dev/null | head -1 | grep -q feature/; then
    git_branching_hint="feature-branch"
  else
    git_branching_hint="trunk-based"
  fi

  # Recent files: most-recently-touched, sorted unique, capped at 200.
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    git_recent_files+=("$f")
  done < <(git -C "$TARGET_ABS" log --name-only --pretty=format: -n 50 2>/dev/null | awk 'NF' | awk '!seen[$0]++' | head -200)
fi

# ----------------------------------------------------------------------------
# TODO / FIXME tally (only on language files; never on secret-skipped files)
# ----------------------------------------------------------------------------

todo_count=0
fixme_count=0
if command -v grep >/dev/null 2>&1; then
  # Build the --include args from LANG_EXTENSIONS.
  include_args=()
  for mapping in "${LANG_EXTENSIONS[@]}"; do
    ext="${mapping%%:*}"
    include_args+=( --include="*.${ext}" )
  done
  # Exclude prune dirs.
  exclude_args=()
  for d in "${PRUNE_DIRS[@]}"; do
    exclude_args+=( --exclude-dir="$d" )
  done
  todo_count=$(grep -rE '\bTODO\b' "${include_args[@]}" "${exclude_args[@]}" "$TARGET_ABS" 2>/dev/null | wc -l)
  fixme_count=$(grep -rE '\bFIXME\b' "${include_args[@]}" "${exclude_args[@]}" "$TARGET_ABS" 2>/dev/null | wc -l)
  todo_count="${todo_count//[[:space:]]/}"
  fixme_count="${fixme_count//[[:space:]]/}"
fi

# ----------------------------------------------------------------------------
# Emit JSON
# ----------------------------------------------------------------------------

# Languages — sort by line_count descending, include only >=1% share.
# Build a sortable list, then emit.
lang_lines_pairs=()
for i in "${!LANG_NAMES_SEEN[@]}"; do
  lang_lines_pairs+=("${LANG_LINES[$i]}|${LANG_NAMES_SEEN[$i]}")
done
sorted_pairs=()
if [ "${#lang_lines_pairs[@]}" -gt 0 ]; then
  while IFS= read -r line; do
    sorted_pairs+=("$line")
  done < <(printf '%s\n' "${lang_lines_pairs[@]}" | sort -t'|' -k1,1 -nr)
fi

languages_json="["
first=1
for pair in "${sorted_pairs[@]}"; do
  lc="${pair%%|*}"
  name="${pair#*|}"
  if [ "$total_loc" -gt 0 ]; then
    pct=$(awk -v lc="$lc" -v t="$total_loc" 'BEGIN { printf "%.1f", (lc / t) * 100 }')
  else
    pct="0.0"
  fi
  # Skip languages below 1%.
  if [ "$(awk -v p="$pct" 'BEGIN { print (p+0 >= 1.0) ? 1 : 0 }')" = "0" ]; then
    continue
  fi
  [ "$first" = "1" ] && first=0 || languages_json+=","
  languages_json+="{\"name\":\"$(json_escape "$name")\",\"percent\":$pct,\"line_count\":$lc}"
done
languages_json+="]"

# Generic string-array JSON builder.
emit_string_array() {
  local arr_name="$1"
  eval "local arr=( \"\${${arr_name}[@]}\" )" 2>/dev/null || arr=()
  local out="["
  local first=1
  local x
  for x in "${arr[@]:-}"; do
    [ -z "$x" ] && continue
    [ "$first" = "1" ] && first=0 || out+=","
    out+="\"$(json_escape "$x")\""
  done
  out+="]"
  printf '%s' "$out"
}

manifests_json="$(emit_string_array manifests)"
entry_points_json="$(emit_string_array entry_points)"
skipped_secrets_json="$(emit_string_array skipped_secrets)"
recent_files_json="$(emit_string_array git_recent_files)"

# Sub-projects JSON.
sub_projects_json="["
first=1
for i in "${!sub_project_paths[@]}"; do
  [ "$first" = "1" ] && first=0 || sub_projects_json+=","
  sub_projects_json+="{\"path\":\"$(json_escape "${sub_project_paths[$i]}")\","
  sub_projects_json+="\"name\":\"$(json_escape "${sub_project_names[$i]}")\","
  sub_projects_json+="\"last_modified\":\"$(json_escape "${sub_project_mtimes[$i]}")\"}"
done
sub_projects_json+="]"

# Git block.
if [ "$GIT_IS_REPO" = "true" ]; then
  git_json="{\"is_git_repo\":true,"
  git_json+="\"remote_url\":$([ -n "$git_remote_url" ] && printf '"%s"' "$(json_escape "$git_remote_url")" || printf 'null'),"
  git_json+="\"commit_sha\":$([ -n "$git_commit_sha" ] && printf '"%s"' "$git_commit_sha" || printf 'null'),"
  git_json+="\"current_branch\":$([ -n "$git_branch" ] && printf '"%s"' "$(json_escape "$git_branch")" || printf 'null'),"
  git_json+="\"branching_model_hint\":\"$git_branching_hint\","
  git_json+="\"recent_files\":$recent_files_json}"
else
  git_json="{\"is_git_repo\":false,\"remote_url\":null,\"commit_sha\":null,\"current_branch\":null,\"branching_model_hint\":null,\"recent_files\":[]}"
fi

# Final assembly.
sampled="false"
sampling_rate="null"

printf '{'
printf '"schema_version":%s,' "$SCHEMA_VERSION"
printf '"target_path":"%s",' "$(json_escape "$TARGET_ABS")"
printf '"git":%s,' "$git_json"
printf '"languages":%s,' "$languages_json"
printf '"manifests":%s,' "$manifests_json"
printf '"entry_point_candidates":%s,' "$entry_points_json"
printf '"todo_count":%s,' "$todo_count"
printf '"fixme_count":%s,' "$fixme_count"
printf '"total_files":%s,' "$total_files"
printf '"total_loc":%s,' "$total_loc"
printf '"sub_projects":%s,' "$sub_projects_json"
printf '"skipped_secret_files":%s,' "$skipped_secrets_json"
printf '"sampled":%s,' "$sampled"
printf '"sampling_rate":%s' "$sampling_rate"
printf '}\n'
