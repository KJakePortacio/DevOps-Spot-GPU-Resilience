# Spot GPU Resilience: Plan and Deliverables

Plan for the spot-GPU resilience task: preemption handling, checkpoint-restart and mid-inference recovery, measured on a local kind cluster. Start 2026-12-30, submit 2027-01-13.

## How this plan works

- 10 build days (about 3 hours each) followed by buffer days, a clean-clone test on 12 Jan and submission on 13 Jan. If you skip a day, slide the plan and use the decision gates and the cut list to decide what to drop.
- Everything that touches kind, Docker or Podman runs in your own terminal. An AI agent can draft code, manifests and report text, but its sandbox cannot reach your cluster, so it cannot verify anything.
- Every number in the report must come from a file in evidence/. Mark anything you have not verified as \[verify\] and clear all of them before submitting.
- End each day with a commit, a push and three lines in docs/worklog.md (done, blocked, next). Log every obstacle in REPORT.md section 8 the moment it happens.
- Habits carried over: pin everything (tag plus digest), measure before and after, and write honestly what kind could and could not show.

## What you are building

A kind cluster (1 control-plane, 2 workers, Docker provider, your 16 GB laptop) running:

- **Training Job** (CPU PyTorch, tiny model, deterministic) that checkpoints to a directory shared by both workers.
- **Inference Deployment** (3 replicas, simulated slow inference) with a SIGTERM drain handler, readiness probe and preStop delay, plus a **naive variant** that dies on SIGTERM.
- **Load generator** that records what clients actually see.
- **Chaos script** that preempts pods on a schedule in two modes: graceful (Eviction API, so SIGTERM and a grace period) and hard (grace period 0, effectively SIGKILL).
- **Prometheus and Grafana** in the cluster, measuring recovery. The metrics are the proof.

Why two modes: AWS gives a 2-minute notice and GCP a short one, so a workload can use the notice to checkpoint or drain. A hard kill gives no notice, so only the last periodic checkpoint saves you. The report should show both outcomes with data.

## Definition of done

- REPORT.md covers AWS Spot interruption notices, GCP preemption, in-flight request draining, checkpoint cadence tradeoffs and queue-based rerouting, each with cited sources.
- Demo (a): a training run is preempted at least 3 times (mixed graceful and hard) and finishes with no data loss.
- Demo (b): an inference service drains in-flight requests cleanly on graceful preemption, with a naive baseline for contrast.
- A chaos script with documented modes, a seed and an event log.
- Prometheus metrics and one provisioned dashboard that prove the recovery.
- A cost/resilience table for naive, checkpointed and queued-rerouting patterns, from a reproducible model calibrated against your measurements.
- All versions pinned by tag and digest in VERSIONS.md; images scanned with the same scanner as before.
- A limitations section naming what needed a real multi-GPU cluster versus what kind could show.

## Success criteria (write these into the report before you run the demos)

- **Training, no data loss:** the final weights hash equals an uninterrupted baseline with the same seed and step count (or a documented tolerance if bitwise equality fails), and the ledger shows every step from 1 to N executed with the same batch hash as the baseline. Steps recomputed after a resume are allowed and counted as lost work.
- **Recovery:** time from kill to first new training step (recovery time), and steps recomputed (lost work), are measured for each kill.
- **Inference drain:** with 3 replicas and steady load, graceful preemption produces zero client-visible errors, and in-flight requests at SIGTERM reach zero before exit. The naive baseline must show errors, otherwise your test is not sensitive enough.
- **Hard kill:** state plainly that in-flight requests are lost without a notice, and show how the queue pattern changes that (at the cost of duplicates).

## Metrics contract

| Metric | Type | Source | Meaning |
| --- | --- | --- | --- |
| train\_step | gauge | trainer | current step |
| train\_last\_checkpoint\_step | gauge | trainer | step of last durable checkpoint |
| train\_checkpoint\_seconds | histogram | trainer | time to write one checkpoint |
| train\_resumes\_total | counter | trainer | starts that loaded a checkpoint |
| train\_steps\_replayed\_total | counter | trainer | steps recomputed after a resume (lost work) |
| inference\_inflight\_requests | gauge | server | requests currently being served |
| inference\_requests\_total{code} | counter | server | responses by status |
| inference\_drain\_seconds | gauge | server | SIGTERM to exit |
| inference\_drain\_abandoned\_total | counter | server | requests cut off when the drain timed out |
| loadgen\_requests\_total{outcome} | counter | load generator | client-observed ok, error, timeout |
| chaos\_preemptions\_total{mode} | counter | chaos | kills issued |
| chaos\_last\_preemption\_timestamp\_seconds | gauge | chaos | for dashboard annotations |

Counters reset when a pod restarts, so use increase() and resets() in queries. Treat the ledger and chaos event log as the source of truth, and Prometheus as the live cross-check.

## Repo layout (new repo, suggested name DevOps-Spot-GPU-Resilience)

```
kind/          cluster.yaml
k8s/           observability/, training/, inference/, chaos/ (manifests, RBAC)
train/         train.py, Dockerfile, requirements.lock
serve/         app.py, Dockerfile
loadgen/       loadgen.py
chaos/         chaos.py
model/         cost_model.py
grafana/       provisioning/, dashboards/
prometheus/    rules/, tests/ (optional)
scripts/       up.sh, demo-train.sh, demo-inference.sh, down.sh, analyze-*.py
scans/  evidence/  docs/  VERSIONS.md  REPORT.md  README.md
```

## Decision gates and cut list

- **Gate 1 (end of Day 3):** a training run on kind survives a hard and a graceful kill and matches the baseline hash. If not, spend Day 4 fixing it and cut the cadence experiment to two intervals.
- **Gate 2 (end of Day 6):** the inference drain matrix is measured. If not, cut the dashboard polish, not the matrix.
- **Cut list, in order:** GPU smoke test, mock IMDS notice poller, node-loss scenario, queue demo (keep the analytic version and say so), alert rules.
- **Never cut:** pins with digests, the ledger proof of no data loss, the naive-versus-graceful measurement, the limitations section.

---

## Day 1: Wed 30 Dec. Repo, pinned cluster, Prometheus

**Goal:** a pinned 3-node kind cluster with Prometheus scraping a test pod.

1. Create the repo and folder layout above. Add README and REPORT.md skeletons (sections: 1 environment, 2 preemption mechanisms, 3 draining, 4 checkpointing, 5 queue rerouting, 6 demo and results, 7 cost/resilience table, 8 obstacle log, 9 limitations, 10 reproduce).
2. Check your tools: `docker info | head`, `free -h`, `kind version`, `kubectl version --client`. kind defaults to Docker. If you only have Podman, kind’s Podman provider is experimental and rootless needs extra cgroup setup \[verify\]; decide today and log the decision.
3. Look up and pin: the latest kind release (use the kindest/node image and digest listed in that release’s notes), kubectl within one minor version of the node image, the Prometheus 3.13 LTS line (same as your last task), a Python base image, and a CPU PyTorch version. Write tag and digest for each into VERSIONS.md. Do not use `latest`.
4. Write kind/cluster.yaml: 1 control-plane, 2 workers, and an extraMounts entry on the workers mapping a host `./data` directory to `/data` so both workers see the same checkpoint directory (it stands in for shared storage like EFS or GCS). If Fedora’s SELinux blocks writes, look at the `selinuxRelabel` option for kind extraMounts \[verify\]. Create it: `kind create cluster --config kind/cluster.yaml --name spot-lab`.
5. Deploy Prometheus in an observability namespace with plain manifests (Deployment, ConfigMap, RBAC for pod discovery). Scrape any pod annotated `prometheus.io/scrape: 'true'`. Pin the image by digest.
6. Smoke test with a throwaway pod that exposes a metric; confirm the target is up in Prometheus (port-forward 9090).
7. Start collecting source notes for report section 2 (see the facts list at the end).

**Done when:** `kubectl get nodes` shows 3 Ready nodes, Prometheus shows the test target up, VERSIONS.md is complete, skeleton pushed. **Evidence:** evidence/day1-cluster.txt (nodes, versions) and a Prometheus targets screenshot. **If stuck:** drop to 1 control-plane and 1 worker and log why.

## Day 2: Thu 31 Dec. Training workload with atomic checkpoints (no Kubernetes yet)

**Goal:** a deterministic trainer that survives kill -9 and reproduces a baseline hash.

1. Write train/train.py: a tiny model on synthetic data, where the batch for step s is generated from an RNG seeded with (seed, s), so data order is a pure function of the step. Flags: --steps, --ckpt-every, --ckpt-dir, --seed, --step-sleep-ms (so a run lasts minutes, not seconds). Set deterministic algorithms and a fixed thread count.
2. Checkpoint contents: model, optimizer, step, Python/NumPy/torch RNG states, config hash. Write to a temp file, fsync, then `os.replace` to `ckpt-<step>.pt`, update a LATEST pointer last, keep the last 3, and store a checksum. On start, load the newest checkpoint that verifies and fall back to the previous one if it is corrupt.
3. Ledger: append one line per step (step, batch hash, loss) to ledger.jsonl and flush. On resume, write a resumed\_from\_step marker. Steps re-executed after a resume are replays.
4. Signals: on SIGTERM set a flag, and at the next step boundary write a checkpoint and exit 0. No handler is needed for a hard kill; resume handles it.
5. Expose the trainer metrics from the contract on port 8000 (prometheus\_client).
6. Baseline: run uninterrupted to N steps (about 3 to 5 minutes), record the SHA-256 of the final weights and the final loss in evidence/day2-baseline.json. Run it twice. If the hashes differ, fix determinism before going on; if you cannot, use a loss tolerance and say so.
7. Local kill test: start, `kill -9` at a random time, restart with the same directory, finish. Compare the hash. Repeat with SIGTERM.
8. Build a non-root image with the pinned base, scan it with your usual scanner and save the baseline in scans/.

**Done when:** the baseline hash is reproducible and the kill -9 run ends with the same hash and a gap-free ledger.

## Day 3: Fri 1 Jan. Training on kind with the chaos script

**Goal:** Gate 1, resume proven under Kubernetes.

1. Load the image into kind (`kind load docker-image`), and use `imagePullPolicy: IfNotPresent` with a pinned tag.
2. Write the training Job: hostPath volume `/data`, scrape annotations, `restartPolicy: Never`, a `backoffLimit` above your planned kill count, and a `podFailurePolicy` that ignores pod failures caused by disruption (condition DisruptionTarget) so graceful evictions do not burn the retry budget. Hard kills may still count, so keep the backoffLimit high \[verify against your Kubernetes version\].
3. Write chaos/chaos.py with flags --namespace, --selector, --mode graceful|hard, --every, --jitter, --count, --seed, --once. Graceful means the Eviction API (SIGTERM, then the grace period, and it respects PodDisruptionBudgets). Hard means delete with grace period 0. Log each event as JSON lines (time, pod, mode) to evidence/ and expose the chaos metrics. Note in the report that `kubectl delete pod` and `kubectl exec ... kill -TERM 1` are different: the second only restarts a container inside the same pod.
4. Give the chaos script RBAC (list and delete pods, create pods/eviction) and run it as a Deployment, or as a host CLI for ad-hoc kills.
5. Dry run: start the Job, wait 30 seconds, kill once gracefully, then once hard. Watch the replacement pod resume from the checkpoint.
6. Full run: complete the training with at least 3 mixed kills on a seeded schedule. Compare the final hash and the ledger with the baseline.

**Done when:** hashes match and the ledger has no skipped steps. **Evidence:** chaos event log, ledger, final hash JSON, a Prometheus graph of train\_step with the kills visible.

## Day 4: Sat 2 Jan. Checkpoint cadence and notice-aware checkpointing

**Goal:** measured numbers for the cadence tradeoff.

1. Run the same seeded kill schedule (hard kills at identical times) at three checkpoint intervals (for example 25, 100 and 400 steps), plus a no-checkpoint run as the naive baseline.
2. For each run record: wall time to finish, restarts, steps replayed, and total checkpoint overhead seconds. Write a small script (scripts/analyze-cadence.py) that builds evidence/day4-cadence.md from the ledger and Prometheus.
3. Compare with the Young/Daly estimate: optimal interval is roughly the square root of (2 times checkpoint cost times mean time between failures). Use your measured checkpoint cost and your kill schedule’s mean interval, and note that a tiny model’s checkpoint cost is not representative of a real model.
4. Graceful path: with checkpoint-on-SIGTERM on versus off, under graceful kills only. Expect near-zero replayed steps with it on; measure, do not assume.
5. Start writing report section 4 from these numbers.

**Done when:** the cadence table is committed and each run’s claim is traceable to files.

## Day 5: Sun 3 Jan. Inference service and naive variant

**Goal:** a service that drains correctly, and a variant that does not.

1. Write serve/app.py (standard library HTTP server is enough): POST /infer takes 2 to 4 seconds of simulated work (a small CPU loop with jitter, configurable); GET /healthz (liveness); GET /readyz (readiness, false once draining); GET /metrics.
2. Drain behaviour (default mode): on SIGTERM set draining, make /readyz fail at once, keep accepting new requests for DRAIN\_DELAY seconds (endpoint removal takes time to propagate to every node), then stop accepting, wait for in-flight to reach zero or DRAIN\_TIMEOUT, record the metrics and exit 0. A MODE=naive setting keeps the default SIGTERM behaviour (the process dies immediately).
3. Local test: send a slow request, SIGTERM the server mid-request, and confirm the response still completes in default mode and is cut off in naive mode.
4. Write loadgen/loadgen.py: constant rate (for example 5 requests per second), client-side timeouts, one CSV row per request, plus the loadgen metrics.
5. Build and scan both images.

**Done when:** the local test shows drained versus dropped.

## Day 6: Mon 4 Jan. Inference on kind: the drain matrix

**Goal:** Gate 2, measured client-visible errors across five configurations.

1. Deployment with 3 replicas spread across the workers, a Service, readinessProbe on /readyz with a 1-second period, a preStop sleep (parameter), and terminationGracePeriodSeconds set to at least preStop plus DRAIN\_TIMEOUT plus a margin. Add a PodDisruptionBudget (minAvailable 2) and note in the report that it only guards evictions, not hard kills or node loss.
2. Run the load generator against the Service, then run each configuration for at least 3 kills with steady load:
   - A: naive server, hard kill (the worst case, a baseline).
   - B: naive server, graceful eviction.
   - C: drain handler, preStop 0 (shows the endpoint-removal race, if it is visible on kind).
   - D: drain handler with a preStop delay (the recommended setup).
   - E: drain handler, hard kill (drain cannot help without a notice).
3. For each: client errors and timeouts, in-flight requests at SIGTERM, drain duration, abandoned requests. Write evidence/day6-drain-matrix.md.
4. Also record the grace-period budgets you are simulating: AWS about 120 seconds, GCP 30 seconds (or 120 if configured), and what request lengths each one can drain.

**Done when:** the matrix is committed and D shows zero errors while A and B show errors. If not, your load or kills are not sensitive enough; fix that first.

## Day 7: Tue 5 Jan. Dashboard, optional alerts, soak run

**Goal:** one provisioned dashboard and a long run that proves everything together.

1. Deploy Grafana in the cluster (same pinned version as your last task), provisioned from ConfigMaps with a fixed datasource uid.
2. Dashboard Preemption recovery: train\_step with kill annotations, steps replayed per kill, recovery time, checkpoint age, inference error ratio, in-flight requests, drain duration, chaos events. Every panel needs a title, description and unit, and must use only metrics from the contract.
3. Optional, if time allows: two alert rules (CheckpointStale and TrainingStalled) with promtool tests, and fire at least one live. Your mentor values fired alerts.
4. Soak: run training, inference, load and chaos together for 30 to 40 minutes, with the 2-hour schedule compressed to a mean of 2 to 3 minutes (record the seed). Confirm training finishes with the baseline hash and graceful inference preemptions show zero errors.
5. Screenshots (dashboard idle, during chaos, after).

**Done when:** soak evidence is committed and the dashboard loads from files on a fresh cluster.

## Day 8: Wed 6 Jan. Queue-based rerouting and the cost model

**Goal:** the third pattern, and the cost/resilience table.

1. Queue demo (time-box 3 hours, cut if behind): a pinned Redis, a producer (the load generator), and worker pods. Workers claim a request with LMOVE into a processing list with a lease time, acknowledge by removing it, and a reaper re-queues expired leases. Use idempotency keys so duplicate executions are detectable. Hard-kill workers and measure lost requests (expect 0), duplicates (expect more than 0) and added latency.
2. If you skip the demo, write the pattern analytically and say clearly that it was not measured.
3. Write model/cost\_model.py with every assumption as a named parameter: job length, interruption rate, restart time, checkpoint cost and interval, on-demand and spot prices, queue infrastructure cost, engineering hours. First-order formulas to start with: naive expected time is (1/rate plus restart time) times (e to the power rate times job length, minus 1); checkpointed overhead per unit work is about checkpoint cost divided by interval plus rate times (half the interval plus restart time); queued has zero lost work but duplicate executions and extra infrastructure.
4. Look up real prices for one GPU instance type in one region from the official AWS and GCP pricing pages. Record the URL and date in the report. Do not use remembered prices.
5. Calibrate: compare the model’s predicted lost steps with your Day 4 measurements and report the gap honestly.
6. Produce evidence/day8-cost-table.md: three patterns by cost, expected wall time, lost work, ops complexity, failure modes.

## Day 9: Thu 7 Jan. Report core, plus one stretch

**Goal:** report sections 2 to 5 written from sources and evidence.

1. Write sections 2 to 5 (facts list below), citing official docs with the retrieval date.
2. Pick one stretch if you are on schedule:
   - **Mock notice poller (about 2 hours):** a tiny HTTP server that returns 404 until triggered, then the AWS-style instance-action JSON; a poller thread in the trainer or a sidecar checkpoints immediately and drains on notice. Show the timeline under a 120-second and a 30-second budget. Check the real endpoint path and format in AWS docs first \[verify\].
   - **GPU smoke test on your host (about 1 hour):** run a CUDA training script in your task-1 PyTorch image with `podman kill --signal TERM`, checkpoint CUDA tensors, resume, compare the hash, and watch your DCGM dashboard through the kill. This is the only part that touches the RTX 3050.

## Day 10: Fri 8 Jan. Scans, CI, report completion

1. Scan all built images with the same scanner as before and write scans/SUMMARY.md and a short triage with an exploitable-in-our-stack column (the mentor asked for this last time).
2. Optional CI: a workflow that validates the manifests with a dry-run render, the dashboard JSON, and any promtool tests.
3. Finish sections 6 to 10: results with one line per experiment (what it exercised, what it validated), the cost table, the limitations section, the obstacle log, reproduce-from-scratch with timing.
4. Write the README: what it is, one-command up and demo scripts, limitations. No scaffold or TBD text left.
5. Run an independent review (adapt the Copilot verification prompt from your last task) and fix its blockers.

## 9 to 11 Jan: buffer

Fix review findings, re-run any experiment that did not meet its success criterion, and rest.

## Day 11: Tue 12 Jan. Clean-clone test

Clone fresh, follow only the README, run up.sh and both demo scripts, and time it. Fix whatever breaks and log it in section 10. Tag the repo.

## Day 12: Wed 13 Jan. Submit

Final grep for TBD, \[verify\], TODO and scaffold in README.md, REPORT.md and VERSIONS.md. Check the repo in a private browser window. Submit with a short summary and a note on any success criterion that was not met and why.

---

## Honest limitations to document (adapt to what you actually run)

**Demonstrated on kind:** SIGTERM and grace-period mechanics, Eviction versus hard deletion, rescheduling, checkpoint atomicity and resume correctness, request draining and the endpoint-removal race, queue redelivery, metrics-based proof of recovery.

**Needed a real multi-GPU or cloud cluster, and not shown here:** real spot notices and their timing (IMDS, EventBridge, GCP metadata), cloud node-termination handlers acting on real nodes, real node loss (kubelet and node-controller delays), CUDA context and GPU memory loss, multi-GPU and multi-node training (NCCL rendezvous, torchrun elastic, sharded FSDP or DeepSpeed checkpoints), realistic checkpoint sizes and storage latency (object storage), GPU scheduling and device plugins, and real interruption-rate statistics. Say which of these your optional stretches covered.

## Facts to verify and cite in report section 2

- **GCP Spot VMs** (docs.cloud.google.com/compute/docs/instances/spot): the preemption notice is a metadata update; the notice duration can be 0 seconds (default) or 120 seconds; the ACPI G2 soft-off signal then starts a best-effort shutdown period of up to 30 seconds, followed by G3 power-off. GKE’s default graceful node shutdown gives pods a 30-second budget, split between normal and system pods.
- **AWS Spot:** a 2-minute interruption warning via the instance metadata service and an EventBridge event, plus the earlier rebalance recommendation signal. I have not re-checked the current wording, so confirm on the AWS Spot interruption documentation and cite it.
- **Kubernetes:** pod termination order (preStop hook, SIGTERM, grace period, SIGKILL), endpoint removal in parallel with termination, Eviction API versus delete, PodDisruptionBudgets and voluntary versus involuntary disruptions, Job podFailurePolicy and the DisruptionTarget condition (check which release made it stable), graceful node shutdown.
- **Checkpointing:** what must be saved to resume exactly (model, optimizer, scheduler, RNG, data position), atomic writes, async and sharded checkpoints, and the Young/Daly interval.
- **Queue patterns:** visibility timeouts (SQS), ack deadlines (Pub/Sub), at-least-once delivery, idempotency keys, dead-letter queues, and why mid-stream responses are hard to re-route.
