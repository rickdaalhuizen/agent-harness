#!/bin/sh
# Apply safe lint fixes and formatting to the file Claude just edited.
# PHP goes to Mago in projects with a mago.toml, everything else to a local Oxlint and Oxfmt,
# so other repos are left alone and nothing is downloaded.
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

case "$file" in
  *.php)
    command -v mago >/dev/null 2>&1 || exit 0
    dir=$(find_up mago.toml) || exit 0
    cd "$dir" || exit 0
    mago lint --fix "$file"
    mago fmt "$file"
    ;;
  *)
    dir=$(find_up node_modules/.bin/oxlint) || exit 0
    bin="$dir/node_modules/.bin"
    "$bin/oxlint" --fix --no-error-on-unmatched-pattern "$file"
    [ -x "$bin/oxfmt" ] && "$bin/oxfmt" --no-error-on-unmatched-pattern "$file"
    ;;
esac
exit 0
