#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PINS_FILE="$ROOT_DIR/pins.txt"

if [[ ! -f "$PINS_FILE" ]]; then
  printf 'ERROR: pin list not found: %s\n' "$PINS_FILE" >&2
  exit 1
fi
if ! command -v skopeo >/dev/null 2>&1; then
  printf 'ERROR: skopeo is required to resolve image digests.\n' >&2
  exit 1
fi
if ! command -v jq >/dev/null 2>&1; then
  printf 'ERROR: jq is required to read image digests.\n' >&2
  exit 1
fi

failed=0
while IFS= read -r image || [[ -n "$image" ]]; do
  [[ -z "$image" ]] && continue
  if digest="$(skopeo inspect "docker://$image" | jq -er '.Digest')" && [[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]]; then
    printf '%s@%s\n' "$image" "$digest"
  else
    printf 'ERROR: failed to resolve a sha256 digest for %s\n' "$image" >&2
    failed=1
  fi
done < "$PINS_FILE"

if (( failed != 0 )); then
  exit 1
fi

