#!/usr/bin/env bash
# Rejects a commit message that the release notes cannot be built from.
#
# This is a gate rather than a linter because the message *is* the changelog:
# `tool/release/notes.sh` reads these bodies and publishes them, so a commit
# that does not carry both languages leaves a hole in a note that users read.
# There is no second place to fix it — the message is immutable once pushed,
# and the only repair is a rebase. Catching it at the gate is what keeps that
# repair small.
#
# Usage:  tool/check/commits.sh [<range>]
#         tool/check/commits.sh origin/main..HEAD
#         tool/check/commits.sh --message <file>   # a literal message
#
# With no range it checks HEAD alone, which is what a commit-msg hook wants.
#
# `--message` judges a message that is not a commit yet — a draft, before you
# spend a `git commit` on it. `tool/commit.sh --message <file>` is the caller.
#
# It used to exist for a different reason: squash merging, where the commit that
# lands on main is built from the PR title and description and no gate had ever
# seen it. `332fb8f3 Fix report (#529)` is on main because of that — never a
# commit anybody wrote, and unrepairable. Squash merging is off now (Settings →
# Pull requests), so what lands on main is what this gate walked.
set -uo pipefail

mode=range
range="${1:-HEAD~1..HEAD}"
if [ "${1:-}" = "--message" ]; then
  mode=message
  msg_file="${2:?--message needs a file}"
fi

# Types that end up in front of a user, and therefore must be bilingual. The
# rest (chore, ci, docs, style, test, build) may be one line: nobody reads a
# release note to find out that the lockfile moved.
readonly USER_FACING='feat|fix|perf'
readonly ALL_TYPES='feat|fix|perf|refactor|docs|test|chore|build|ci|style|revert'

# A changelog entry, in one expression:  Category(locale): text
#
# One line per entry, so the note is extracted rather than parsed out of prose.
# The old scheme split a prose body on a `=== 中文 ===` marker, which a
# squash-merge destroyed by concatenating four bodies into one — and which
# could never carry more than the two languages the marker separated.
readonly LINE_RE='^(New|Optimization|Fix)\(([A-Za-z]{2,3}(-[A-Za-z0-9]+)*)\):[[:space:]]*(.+)$'

# The two every user-facing change must carry: the app's own language, and the
# one everyone else falls back to. The rest are optional and arrive whenever
# somebody writes them.
readonly REQUIRED_LOCALES='zh-Hant en-US'

# Kept in step with lib/l10n/*.arb — a typo'd locale is worse than a missing
# one, because it publishes a language block no reader is ever served.
readonly KNOWN_LOCALES='zh-Hant zh-Hans zh-Hant-HK en-US ja-JP ko-KR th-TH vi-VN id-ID fil-PH'

readonly SUMMARY_MAX=72

fail=0
note() {
  printf '  %s\n' "$1" >&2
}

check_one() { # <subject> <body> <label>
  local subject body short bad
  local entries locales line loc cand
  local entry_cat entry_loc has_locale base n cat
  subject="$1"
  body="$2"
  short="$3"
  bad=0

  # GitHub appends ` (#123)` to the summary of a merged pull request. The
  # author did not write it and cannot prevent it, so counting it against the
  # limit fails a commit that passed this very gate while the PR was open — and
  # fails it on `main`, where the prescribed repair (rebase, force-push) is not
  # available. Judge the summary the author actually wrote.
  subject="$(printf '%s' "$subject" | sed -E 's/ \(#[0-9]+\)$//')"

  # 1. The summary line.
  if ! printf '%s' "$subject" | grep -Eq "^($ALL_TYPES)(\([a-z0-9._-]+\))?: .+"; then
    note "summary must be '<type>(<scope>): <summary>' with type one of: ${ALL_TYPES//|/, }"
    bad=1
  fi
  if [ "${#subject}" -gt "$SUMMARY_MAX" ]; then
    note "summary is ${#subject} characters; the limit is $SUMMARY_MAX"
    bad=1
  fi
  case "$subject" in
  *.) note "summary must not end with a period"; bad=1 ;;
  esac
  # The summary is English so a release note reads in one voice. Testing for
  # ASCII rather than for CJK ranges: it is one portable expression instead of
  # a `grep -P` that BSD grep does not have (and would silently pass on a Mac),
  # and it catches kana, Hangul and emoji in the same breath.
  if printf '%s' "$subject" | LC_ALL=C grep -q '[^ -~]'; then
    note "summary must be plain-ASCII English — 中文 belongs in the entry lines"
    bad=1
  fi

  # 2. Nothing that credits a tool. A commit is authored by a person; an agent
  #    that adds itself to the record makes the history lie about who is
  #    accountable for the change.
  # A tool crediting itself, not a person crediting a person. GitHub writes
  # `Co-authored-by:` itself when it squashes a pull request whose commits have
  # more than one author — and that trailer is the *only* remaining record of
  # who wrote it, because the squash sets the author to whoever pressed merge.
  # Banning the trailer outright therefore destroyed exactly the attribution it
  # was meant to protect.
  # Dependabot signs every commit it writes (`Signed-off-by: dependabot[bot]
  # <support@github.com>`) and GitHub offers no setting to turn that off, so the
  # trailer failed dependency PRs on a rule about tools crediting themselves —
  # permanently, because the message cannot be edited once Dependabot has pushed
  # it. Drop exactly that line before judging the rest; a real tool trailer
  # beside it is still caught.
  local judged
  judged="$(printf '%s\n' "$body" |
    grep -Evi '^Signed-off-by: dependabot\[bot\] <support@github\.com>$' || true)"
  if printf '%s\n' "$judged" |
    grep -Eqi '^(Co-authored-by|Signed-off-by):.*(claude|copilot|cursor|gpt|codex|gemini|\[bot\]|noreply@anthropic|openai)'; then
    note "no tool in a Co-authored-by / Signed-off-by trailer"
    bad=1
  fi
  # `co-authored` is deliberately absent here: the rule above judges that
  # trailer by *who* it credits, and repeating it as a bare keyword would take
  # the decision back.
  if printf '%s' "$body" | grep -Eqi 'generated with|🤖|claude\.com|openai\.com'; then
    note "no tool attribution in the message"
    bad=1
  fi

  # 3. Changelog lines. These are what tool/release/notes.sh publishes, so a
  #    mistake here is a hole in something users read, and the message cannot
  #    be edited after it is pushed.
  # Whole-line match: the marker is only a mistake when it is being *used* as
  # a separator. Quoting it inline while explaining why it went away is not.
  if printf '%s\n' "$body" | grep -Fxq -- '=== 中文 ==='; then
    note "'=== 中文 ===' is gone — declare entries as 'New(zh-Hant): ...' lines"
    bad=1
  fi

  # Parse changelog entries with Bash's built-in ERE matcher.
  # Avoid passing complex regex arguments through external grep on Windows.
  entries=''
  locales=''

  while IFS= read -r line; do
    [[ -n "$line" ]] || continue

    if [[ "$line" =~ $LINE_RE ]]; then
      entries+="${entries:+$'\n'}$line"

      loc="${BASH_REMATCH[2]}"
      case " $locales " in
        *" $loc "*) ;;
        *) locales+="${locales:+ }$loc" ;;
      esac
    elif [[ "$line" == "New "* || "$line" == "New("* ||
            "$line" == "Optimization "* || "$line" == "Optimization("* ||
            "$line" == "Fix "* || "$line" == "Fix("* ]]; then
      note "malformed entry: $line"
      note "  expected  Category(locale): text  e.g. New(en-US): the map …"
      bad=1
    fi
  done <<< "$body"

  # Every declared locale must be one the app actually ships.
  for loc in $locales; do
    case " $KNOWN_LOCALES " in
      *" $loc "*) ;;
      *)
        note "unknown locale '$loc' — one of: ${KNOWN_LOCALES// /, }"
        bad=1
        ;;
    esac
  done

  # A user-facing type must say what to publish; nothing else has to.
  if [[ "$subject" =~ ^(feat|fix|perf)(\(|:) ]]; then
    if [[ -z "$entries" ]]; then
      note "a $USER_FACING commit needs at least one 'New|Optimization|Fix(<locale>): ...' line"
      bad=1
    else
      # Every required locale must have at least one valid entry.
      for loc in $REQUIRED_LOCALES; do
        case " $locales " in
          *" $loc "*) ;;
          *)
            note "missing $loc entries — every published entry needs one"
            bad=1
            ;;
        esac
      done

      # Languages are published as parallel lists.
      # Count entries per category and locale.
      for cat in New Optimization Fix; do
        base=0
        while IFS= read -r line; do
          [[ -n "$line" ]] || continue
          if [[ "$line" =~ $LINE_RE ]]; then
            entry_cat="${BASH_REMATCH[1]}"
            entry_loc="${BASH_REMATCH[2]}"
            if [[ "$entry_cat" == "$cat" && "$entry_loc" == "zh-Hant" ]]; then
              ((base += 1))
            fi
          fi
        done <<< "$entries"
        for loc in $locales; do
          [[ "$loc" != "zh-Hant" ]] || continue
          n=0
          while IFS= read -r line; do
            [[ -n "$line" ]] || continue
            if [[ "$line" =~ $LINE_RE ]]; then
              entry_cat="${BASH_REMATCH[1]}"
              entry_loc="${BASH_REMATCH[2]}"
              if [[ "$entry_cat" == "$cat" && "$entry_loc" == "$loc" ]]; then
                ((n += 1))
              fi
            fi
          done <<< "$entries"
          if (( n != 0 && n != base )); then
            note "$cat has $base zh-Hant entries but $n for $loc — they must pair up"
            bad=1
          fi
        done
      done
    fi
  fi

  # 4. `Platform:` is required once there are changelog entries. The release
  #    note marks every entry with its platforms, and a missing trailer used to
  #    mean "both" in silence — so a change that was Android-only but never
  #    said so shipped marked for iOS as well. `all` is a decision; leaving the
  #    trailer out is not one, so it fails here, where whoever wrote the commit
  #    sees it.
  platform="$(printf '%s\n' "$body" | sed -n 's/^[Pp]latform: *//p' | head -n 1)"
  if [ -n "$entries" ] && [ -z "$platform" ]; then
    note "Platform: is required with changelog entries — 'all', 'android' or 'ios'"
    bad=1
  elif [ -n "$platform" ]; then
    case "$(printf '%s' "$platform" | tr '[:upper:]' '[:lower:]')" in
    all | android | ios) ;;
    *)
      note "Platform: must be 'all', 'android' or 'ios' — got '$platform'"
      bad=1
      ;;
    esac
  fi

  if [ "$bad" -ne 0 ]; then
    printf '\n✗ %s  %s\n' "$short" "$subject" >&2
    fail=1
  fi
}

if [ "$mode" = message ]; then
  check_one "$(head -n 1 "$msg_file")" "$(tail -n +2 "$msg_file")" "PR title"
else
  commits="$(git rev-list --no-merges "$range" 2>/dev/null || true)"
  if [ -z "$commits" ]; then
    echo "commit gate: no commits in $range"
    exit 0
  fi
  for sha in $commits; do
    check_one "$(git log -1 --format=%s "$sha")" \
      "$(git log -1 --format=%b "$sha")" "$(git log -1 --format=%h "$sha")"
  done
fi

if [ "$fail" -ne 0 ]; then
  if [ "$mode" = message ]; then
    # No rebase involved: nothing is committed yet. Editing the PR's title and
    # description on GitHub is the whole fix, and it re-runs this check.
    cat >&2 <<'EOF'

That message is a draft — nothing has been committed. Fix it and run again,
which is the whole point of checking it before spending a `git commit` on it:
once pushed, a message can only be repaired by a rebase and a force-push.

The format is in commit.md.
EOF
  else
    cat >&2 <<'EOF'

A commit message cannot be edited after the fact, so this has to be fixed by
rewriting the commits and force-pushing the branch:

    git rebase -i <base>          # mark the offenders as `reword`
    git push --force-with-lease

`--force-with-lease` rather than `--force`: it refuses if someone else has
pushed in the meantime, which is the case where a plain force-push silently
destroys their work.

The format is in commit.md.
EOF
  fi
  exit 1
fi

if [ "$mode" = message ]; then
  echo "commit gate: the draft message is OK"
else
  echo "commit gate: $(printf '%s\n' "$commits" | wc -l | tr -d ' ') commit(s) OK"
fi
