#!/bin/sh
# Apply safe lint fixes and formatting to the file Claude just edited, then report what is left.
# PHP goes to Mago in projects with a mago.toml, shell scripts to shellcheck, everything else to a local Oxlint and Oxfmt,
# so other repos are left alone and nothing is downloaded.
# Exit 2 on a PostToolUse hook does not block, it only shows stderr to Claude.
file=$(jq -r '.tool_input.file_path // empty')
[ -n "$file" ] || exit 0

# Prints the nearest directory above the file that contains $1 (monorepo-safe)
find_up() {
  dir=$(dirname "$file")
  while [ "$dir" != "/" ] && [ ! -e "$dir/$1" ]; do
    dir=$(dirname "$dir")
  done
  [ -e "$dir/$1" ] && echo "$dir"
}

report() {
  [ -n "$1" ] || exit 0
  printf 'Lint errors left in %s after autofix:\n%s\n' "$file" "$1" >&2
  exit 2
}

case "$file" in
  *.php)
    command -v mago >/dev/null 2>&1 || exit 0
    dir=$(find_up mago.toml) || exit 0
    cd "$dir" || exit 0
    mago lint --fix "$file" >/dev/null 2>&1
    mago fmt "$file" >/dev/null 2>&1
    left=$(mago lint "$file" 2>&1 | head -n 20)
    mago lint "$file" >/dev/null 2>&1 && exit 0
    report "$left"
    ;;
  *.sh)
    command -v shellcheck >/dev/null 2>&1 || exit 0
    report "$(shellcheck --format=gcc "$file" 2>&1 | head -n 20)"
    ;;
  *)
    dir=$(find_up node_modules/.bin/oxlint) || exit 0
    bin="$dir/node_modules/.bin"
    "$bin/oxlint" --fix --no-error-on-unmatched-pattern "$file" >/dev/null 2>&1
    [ -x "$bin/oxfmt" ] && "$bin/oxfmt" --no-error-on-unmatched-pattern "$file" >/dev/null 2>&1
    left=$("$bin/oxlint" --deny-warnings --format=agent --no-error-on-unmatched-pattern "$file" 2>&1 | head -n 20)
    "$bin/oxlint" --deny-warnings --no-error-on-unmatched-pattern "$file" >/dev/null 2>&1 && exit 0
    report "$left"
    ;;
esac
