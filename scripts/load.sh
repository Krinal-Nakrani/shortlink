#!/usr/bin/env bash
# Sends traffic to ShortLink so the dashboard has something to show.
# Usage: ./scripts/load.sh [seconds] [errors]
#   seconds  how long to run (default 60)
#   errors   "yes" also requests unknown codes, which count as errors (default no)
set -euo pipefail

API_URL="${API_URL:-http://localhost:8000}"
REDIRECT_URL="${REDIRECT_URL:-http://localhost:8001}"
DURATION="${1:-60}"
ERRORS="${2:-no}"

code=$(curl -fsS -X POST "$API_URL/shorten" \
  -H "Content-Type: application/json" \
  -d '{"url": "https://example.com/load"}' \
  | python3 -c 'import sys, json; print(json.load(sys.stdin)["code"])')
echo "Using short code $code for $DURATION seconds (errors: $ERRORS)..."

end=$((SECONDS + DURATION))
rounds=0
while [ "$SECONDS" -lt "$end" ]; do
  curl -s -o /dev/null "$REDIRECT_URL/$code"
  if [ "$ERRORS" = "yes" ]; then
    curl -s -o /dev/null "$REDIRECT_URL/does-not-exist"
    curl -s -o /dev/null "$REDIRECT_URL/also-missing"
  fi
  rounds=$((rounds + 1))
done
echo "Done: $rounds rounds."
