#!/usr/bin/env bash
# Conservative auto-fixer: convert local buffer `sprintf(buf, ...)` -> `snprintf(buf, sizeof(buf), ...)`
# Only modifies occurrences where a local fixed-size array `char name[N];` exists in the same file.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

timestamp=$(date +%s)
branch="wip/autofix-sprintf-${timestamp}"
echo "Creating branch $branch"
git fetch origin
git checkout -b "$branch"

changed=0
shopt -s nullglob
files=( $(git ls-files '*.c' '*.cpp' '*.h' '*.hpp') )
for f in "${files[@]}"; do
  # quick check if file contains sprintf
  if ! grep -q "sprintf\s*(" -- "$f"; then
    continue
  fi

  # Iterate occurrences conservatively: try one-per-file to reduce risk
  while true; do
    loc=$(grep -n "sprintf\s*(" -- "$f" | head -n1 | cut -d: -f1 || true)
    if [ -z "$loc" ]; then
      break
    fi
    line=$(sed -n "${loc}p" "$f")
    # extract first argument to sprintf (buffer name)
    buf=$(echo "$line" | sed -E 's/.*sprintf\s*\(\s*([^,]+),.*/\1/')
    buf=$(echo "$buf" | sed 's/[ &*]//g' | tr -d '[:space:]')
    if [ -z "$buf" ]; then
      break
    fi

    # look for local fixed-size declaration for this buffer in the file
    if grep -Eq "char\s+${buf}\s*\[[^]]+\]" -- "$f"; then
      echo "Auto-fixing $f: converting sprintf -> snprintf for buffer '${buf}'"
      # use perl multiline replace to handle simple cases on the line
      perl -0777 -pe "s/sprintf\s*\(\s*${buf}\s*,/snprintf(${buf}, sizeof(${buf}),/g" -i -- "$f"
      changed=1
      # continue scanning same file for additional matches
      continue
    else
      # no safe local buffer declaration — skip this occurrence
      echo "Skipping $f:$loc — buffer '$buf' has no local fixed-size declaration"
      # remove this occurrence from further consideration to avoid loop
      # replace with a marker so grep won't find it again
      perl -0777 -pe "s/(sprintf\s*\(\s*${buf}\s*,)/__AUTOFIX_MARKER__\1/" -i -- "$f"
      continue
    fi
  done
  # cleanup markers
  if grep -q "__AUTOFIX_MARKER__" -- "$f"; then
    perl -0777 -pe "s/__AUTOFIX_MARKER__//g" -i -- "$f"
  fi
done

if [ "$changed" -eq 1 ]; then
  git add -A
  git commit -m "autofix: convert local sprintf to snprintf (conservative auto-fix)" || true
  git push -u origin "$branch"
  echo "Pushed branch $branch with auto-fixes"
else
  echo "No safe auto-fixes found"
  git checkout -
  git branch -D "$branch" || true
fi
