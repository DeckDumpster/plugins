#!/usr/bin/env bash
# Check that every .json under .claude-plugin/ parses, then validate the marketplace file
# (default .claude-plugin/marketplace.json) against the Claude Code marketplace schema.
set -euo pipefail
file="${1:-.claude-plugin/marketplace.json}"

found=$(find .claude-plugin -name '*.json') || { echo "cannot list .claude-plugin/" >&2; exit 1; }
[ -n "$found" ] || { echo "no .json file under .claude-plugin/" >&2; exit 1; }
while IFS= read -r json; do
  # Slurped, because `jq empty` also accepts an empty file.
  jq -es 'length == 1' "$json" >/dev/null || { echo "invalid JSON: $json" >&2; exit 1; }
done <<<"$found"

entry_ok='def entry_ok:
  (.name | type == "string" and length > 0)
  and (.source | (type == "string" and length > 0)
    or (type == "object" and (.source | type == "string")
        and ((.repo // .url) | type == "string")))
  and (.description | type == "string" and length > 0);'
jq -e "$entry_ok"'
  (.name | type == "string" and length > 0)
  and (.owner | type == "object" and (.name | type == "string" and length > 0))
  and (.plugins | type == "array")
  and all(.plugins[]; entry_ok)
' "$file" >/dev/null || {
  echo "invalid marketplace schema: $file" >&2
  # Name the failing entries; silent when the fault is outside .plugins[].
  jq -r "$entry_ok"'
    .plugins | arrays | to_entries[]
    | select(.value | try (entry_ok | not) catch true)
    | "invalid entry \(.key) (\(.value | .name? // "unnamed"))"
  ' "$file" >&2 || true
  exit 1
}
echo "ok: $file"
