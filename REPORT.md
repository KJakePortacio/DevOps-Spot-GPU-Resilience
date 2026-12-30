# Spot GPU Resilience Report

## 1. Environment

Purpose: record the verified host, runtime, cluster, and tool versions used for the experiments.

## 2. Preemption mechanisms

Purpose: explain AWS Spot, GCP Spot, and Kubernetes termination behavior from cited sources.

## 3. In-flight request draining

Purpose: compare graceful request draining with abrupt termination using client-observed results.

## 4. Checkpointing and cadence

Purpose: measure resume correctness, replayed work, checkpoint overhead, and cadence tradeoffs.

## 5. Queue-based rerouting

Purpose: describe and evaluate message redelivery, duplicate work, and rerouting behavior.

## 6. Demo design and results

Purpose: document the experiment setup, measured outcomes, and evidence files.

## 7. Cost/resilience table

Purpose: compare naive, checkpointed, and queued patterns using named assumptions and measurements.

## 8. Obstacle log

Purpose: record each obstacle and its resolution when it occurs.

| Symptom | Cause | Fix | Time lost |
|---|---|---|---|

## 9. Limitations

Purpose: distinguish behavior shown by kind from behavior that requires real cloud or multi-GPU infrastructure.

## 10. Reproduce from scratch

Purpose: give the commands, prerequisites, evidence checks, and elapsed time needed to repeat the project.

