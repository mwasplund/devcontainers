#!/bin/sh
set -eu

seed="${1:?Usage: sh extract-auth.sh /path/to/seed.json}"
if command -v opencode >/dev/null 2>&1; then
  cli=opencode
elif [ -x "$HOME/.opencode/bin/opencode" ]; then
  cli="$HOME/.opencode/bin/opencode"
else
  echo 'OpenCode auth: host OpenCode CLI not found.' >&2
  exit 1
fi

umask 077
mkdir -p -- "$(dirname -- "$seed")"
tmp="$(mktemp "${seed}.XXXXXX")"
trap 'rm -f -- "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
if ! "$cli" auth export --standalone > "$tmp" 2>/dev/null; then
  echo 'OpenCode auth: export failed; check the host OpenCode version.' >&2
  exit 1
fi
mv -f -- "$tmp" "$seed"
