#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

for tool in kubectl curl jq; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    printf 'ERROR: %s is required for the Day 1 smoke test.\n' "$tool" >&2
    exit 1
  fi
done

local_port=19090
log_file="$(mktemp "$ROOT_DIR/.smoke-port-forward.XXXXXX")"
kubectl -n observability port-forward svc/prometheus "$local_port:9090" >"$log_file" 2>&1 &
port_forward_pid=$!

cleanup() {
  kill "$port_forward_pid" 2>/dev/null || true
  wait "$port_forward_pid" 2>/dev/null || true
  rm -f -- "$log_file"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

printf 'Waiting for Prometheus on localhost:%s.\n' "$local_port"
ready=0
for _ in {1..60}; do
  if curl --silent --fail "http://127.0.0.1:$local_port/-/ready" >/dev/null; then
    ready=1
    break
  fi
  if ! kill -0 "$port_forward_pid" 2>/dev/null; then
    printf 'ERROR: kubectl port-forward exited before Prometheus became ready.\n' >&2
    cat "$log_file" >&2
    exit 1
  fi
  sleep 1
done
if (( ready == 0 )); then
  printf 'ERROR: Prometheus did not become ready on localhost:%s.\n' "$local_port" >&2
  cat "$log_file" >&2
  exit 1
fi

printf 'Waiting for the smoke-metrics target to become healthy.\n'
target_up=0
for _ in {1..60}; do
  targets="$(curl --silent --show-error --fail "http://127.0.0.1:$local_port/api/v1/targets")"
  if jq -e '.data.activeTargets | any(.labels.pod == "smoke-metrics" and .health == "up")' <<<"$targets" >/dev/null; then
    target_up=1
    break
  fi
  sleep 1
done
if (( target_up == 0 )); then
  printf 'ERROR: smoke-metrics was not healthy in Prometheus active targets.\n' >&2
  printf '%s\n' "$targets" | jq '.data.activeTargets'
  exit 1
fi

query_result="$(curl --silent --show-error --fail --get \
  --data-urlencode 'query=smoke_test_up{pod="smoke-metrics"}' \
  "http://127.0.0.1:$local_port/api/v1/query")"
if ! jq -e '[.data.result[] | select(.metric.pod == "smoke-metrics" and .value[1] == "1")] | length == 1' <<<"$query_result" >/dev/null; then
  printf 'ERROR: expected exactly one smoke_test_up sample with value 1 for the smoke Pod.\n' >&2
  printf '%s\n' "$query_result" | jq '.data.result'
  exit 1
fi

printf 'PASS: Prometheus reports smoke-metrics healthy and smoke_test_up=1.\n'

