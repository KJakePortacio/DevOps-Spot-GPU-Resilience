#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
purge_data=0
if [[ "${1:-}" == '--purge-data' && "$#" -eq 1 ]]; then
  purge_data=1
elif [[ "$#" -ne 0 ]]; then
  printf 'Usage: %s [--purge-data]\n' "$0" >&2
  exit 2
fi

if ! command -v kind >/dev/null 2>&1; then
  printf 'ERROR: kind is required to delete cluster spot-lab.\n' >&2
  exit 1
fi

if kind get clusters | grep -Fxq spot-lab; then
  kind delete cluster --name spot-lab
else
  printf 'Cluster spot-lab does not exist; nothing to delete.\n'
fi

if (( purge_data == 1 )); then
  printf 'Removing repository data directory because --purge-data was supplied.\n'
  rm -rf -- "$ROOT_DIR/data"
else
  printf 'Leaving repository data directory untouched.\n'
fi

