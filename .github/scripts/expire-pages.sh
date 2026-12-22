#!/usr/bin/env bash
# Unpublish preview pages that have not changed for MAX_AGE_DAYS days by moving them into _unpublished/.
# GitHub Pages (Jekyll build) does not serve files or folders whose name starts with "_", so a moved
# page returns 404 while its file stays in the repo.
#
# A page is:
#   - a top-level .html file, or
#   - a top-level folder with an index.html (a page with its own assets); the whole folder moves.
# Never moved: README.md, dot files and folders (.github, ...), anything whose name starts with "_"
# (the keep list, _unpublished/ itself), other top-level files, and folders without an index.html.
#
# A page's age is the date of the last commit that touched its path (any change to the file or, for a
# folder, to anything in it). This deliberately does not follow renames: moving a page back from
# _unpublished/, or renaming it, counts as a change at the new path and restarts its time.
#
# Env: MAX_AGE_DAYS (default 30), DRY_RUN (true = only list), KEEP_FILE (default _keep-published.txt),
#      NOW (epoch seconds, for tests). Writes "moved" (space separated) to $GITHUB_OUTPUT when set.
set -euo pipefail

MAX_AGE_DAYS="${MAX_AGE_DAYS:-30}"
DRY_RUN="${DRY_RUN:-false}"
KEEP_FILE="${KEEP_FILE:-_keep-published.txt}"
DEST="_unpublished"
NOW="${NOW:-$(date +%s)}"
cutoff=$(( NOW - MAX_AGE_DAYS * 86400 ))

fmt() { date -u -d "@$1" '+%Y-%m-%d %H:%M UTC' 2>/dev/null || date -u -r "$1" '+%Y-%m-%d %H:%M UTC'; }

if [ "$(git rev-parse --is-shallow-repository)" = "true" ]; then
  echo "::error::This needs the full git history (actions/checkout with fetch-depth: 0)."
  exit 1
fi

keep=()
if [ -f "$KEEP_FILE" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%#*}"                                   # drop comments
    line="$(printf '%s' "$line" | tr -d '[:space:]')"
    line="${line#./}"; line="${line%/}"
    [ -n "$line" ] && keep+=("$line")
  done < "$KEEP_FILE"
fi
is_kept() {
  local k
  for k in ${keep[@]+"${keep[@]}"}; do [ "$k" = "$1" ] && return 0; done
  return 1
}

echo "Pages unchanged for more than $MAX_AGE_DAYS days are unpublished (now: $(fmt "$NOW"), dry run: $DRY_RUN)"
expired=()
for path in *; do
  case "$path" in
    _*|README.md) continue ;;
  esac
  if [ -d "$path" ]; then
    [ -f "$path/index.html" ] || continue
  elif [[ "$path" != *.html ]]; then
    continue
  fi
  if is_kept "$path"; then
    echo "keep    $path (on the keep list)"
    continue
  fi
  last="$(git log -1 --format=%ct -- "$path")"
  if [ -z "$last" ]; then
    echo "skip    $path (not committed yet)"
    continue
  fi
  age=$(( (NOW - last) / 86400 ))
  if [ "$last" -lt "$cutoff" ]; then
    echo "expire  $path (last change $(fmt "$last"), $age days ago)"
    expired+=("$path")
  else
    echo "stay    $path (last change $(fmt "$last"), expires $(fmt $(( last + MAX_AGE_DAYS * 86400 ))))"
  fi
done

if [ "${#expired[@]}" -eq 0 ]; then
  echo "Nothing to unpublish."
elif [ "$DRY_RUN" = "true" ]; then
  echo "Dry run: nothing moved."
else
  mkdir -p "$DEST"
  for path in "${expired[@]}"; do
    # An older unpublished copy of the same page is replaced; it stays in the git history.
    if [ -e "$DEST/$path" ]; then git rm -rq -- "$DEST/$path"; fi
    git mv -- "$path" "$DEST/$path"
    echo "moved   $path -> $DEST/$path"
  done
fi

if [ -n "${GITHUB_OUTPUT:-}" ] && [ "$DRY_RUN" != "true" ]; then
  echo "moved=${expired[*]+"${expired[*]}"}" >> "$GITHUB_OUTPUT"
fi
