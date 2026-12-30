

# DevOps Spot GPU Resilience

**Author:** Khristian Jake Portacio

**Date:** 2026-12-30

This project will demonstrate how checkpointed training, graceful inference draining, and queue-based work handling respond to simulated preemption on a local three-node kind cluster, with Prometheus metrics and recorded evidence used to evaluate recovery behavior.

> **Status: Day 1 foundation, work in progress**

## Quick start

Install kind and kubectl on the host, resolve the pinned digests, then run `scripts/up.sh` and `scripts/smoke-day1.sh` from the repository root. Host and cluster commands remain external to this scaffold.

## Repository layout

- `kind/` — local cluster definition
- `k8s/` — observability, training, inference, and chaos manifests
- `train/`, `serve/`, `loadgen/`, `chaos/` — workload and test code
- `model/` — cost and resilience model
- `prometheus/`, `grafana/` — monitoring configuration
- `scripts/` — host-side setup, teardown, preflight, and smoke-test scripts
- `scans/`, `evidence/` — scan output and experiment evidence
- `docs/` — work log and source notes
- `pins.txt`, `VERSIONS.md` — candidate image references and version record
- `REPORT.md` — report structure

