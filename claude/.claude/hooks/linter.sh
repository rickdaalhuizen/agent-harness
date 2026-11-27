#!/bin/sh
# Apply safe lint fixes and formatting to the files Claude edited, then report what is left.
# Edits only record the path, the files change at Stop: a fix or format between two Edits in one turn
# would make the second Edit's old_string stale.
# PHP goes to Mago in projects with a mago.toml, shell scripts to shellcheck, everything else to a local Oxlint and Oxfmt,
# so other repos are left alone and nothing is downloaded.
# Exit 2 on Stop keeps Claude working on the report.
input=$(cat)
edited="${TMPDIR:-/tmp}/claude-edited-$(printf '%s' "$input" | jq -r '.session_id // empty')"

if [ "$(printf '%s' "$input" | jq -r '.hook_event_name // empty')" = PostToolUse ]; then
  file=$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty')
  [ -n "$file" ] && printf '%s\n' "$file" >> "$edited"
  exit 0
fi

[ -f "$edited" ] || exit 0
files=$(sort -u "$edited")
rm -f "$edited"

# Prints the nearest directory above the file that contains $1 (monorepo-safe)
find_up() {
  dir=$(dirname "$file")
  while [ "$dir" != "/" ] && [ ! -e "$dir/$1" ]; do
    dir=$(dirname "$dir")
  done
  [ -e "$dir/$1" ] && echo "$dir"
}

lint() {
  case "$file" in
    *.php)
      command -v mago >/dev/null 2>&1 || return
      dir=$(find_up mago.toml) || return
      (
        cd "$dir" || exit
        mago lint --fix "$file" >/dev/null 2>&1
        mago fmt "$file" >/dev/null 2>&1
        mago lint "$file" >/dev/null 2>&1 || mago lint "$file" 2>&1 | head -n 20
      )
      ;;
    *.sh)
      command -v shellcheck >/dev/null 2>&1 || return
      shellcheck --format=gcc "$file" 2>&1 | head -n 20
      ;;
    *)
      dir=$(find_up node_modules/.bin/oxlint) || return
      bin="$dir/node_modules/.bin"
      "$bin/oxlint" --fix --no-error-on-unmatched-pattern "$file" >/dev/null 2>&1
      [ -x "$bin/oxfmt" ] && "$bin/oxfmt" --no-error-on-unmatched-pattern "$file" >/dev/null 2>&1
      "$bin/oxlint" --deny-warnings --no-error-on-unmatched-pattern "$file" >/dev/null 2>&1 ||
        "$bin/oxlint" --deny-warnings --format=agent --no-error-on-unmatched-pattern "$file" 2>&1 | head -n 20
      ;;
  esac
}

status=0
while IFS= read -r file; do
  [ -f "$file" ] || continue
  left=$(lint)
  [ -n "$left" ] || continue
  printf 'Lint errors left in %s after autofix:\n%s\n' "$file" "$left" >&2
  status=2
done <<EOF
$files
EOF
exit "$status"
