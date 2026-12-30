#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

for tool in kind kubectl; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    printf 'ERROR: %s is required. Run scripts/preflight.sh and install it on the host.\n' "$tool" >&2
    exit 1
  fi
done

if grep -n 'PIN_ME' kind/cluster.yaml; then
  printf 'ERROR: replace PIN_ME in kind/cluster.yaml with a resolved image digest before setup.\n' >&2
  exit 1
fi
if grep -R -n --include='*.yaml' 'PIN_ME' k8s; then
  printf 'ERROR: replace PIN_ME in Kubernetes manifests with resolved image digests before setup.\n' >&2
  exit 1
fi

mkdir -p ./data
if kind get clusters | grep -Fxq spot-lab; then
  printf 'Cluster spot-lab already exists; skipping creation.\n'
else
  printf 'Creating kind cluster spot-lab from the repository root.\n'
  kind create cluster --config kind/cluster.yaml --name spot-lab
fi

printf 'Applying Prometheus observability manifests and the metrics smoke Pod.\n'
kubectl apply -f k8s/observability/namespace.yaml
kubectl apply -f k8s/observability/
printf 'Waiting for Prometheus rollout.\n'
kubectl rollout status deployment/prometheus -n observability --timeout=180s
printf 'Prometheus deployment rollout completed. Run scripts/smoke-day1.sh to check scraping.\n'

