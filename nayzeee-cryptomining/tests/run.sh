#!/usr/bin/env bash
# Headless checks: syntax of every file, then the server test. Needs lua5.4, lua-dkjson and node.
# With MariaDB and lua-sql-mysql installed: CRYPTOMINING_DB="/path/to.sock;database;user" tests/run.sh
set -e
cd "$(dirname "$0")/.."
for f in $(find . -name '*.lua' -not -path './install/*'); do luac5.4 -p "$f"; done
for f in html/*.js; do [ -f "$f" ] && node --check "$f"; done
lua5.4 tests/run.lua .
for m in none ox qb; do lua5.4 tests/client.lua . $m; done
# pages (need playwright): node tests/shots.mjs out && node tests/clicks.mjs
