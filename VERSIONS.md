# Version record

Image tags and digests are verified from the host. `scripts/resolve-pins.sh` re-resolves container image digests before setup.

| Component | Tag / version | Digest | Source / date | Status |
|---|---|---|---|---|
| kind | v0.33.0 | sha256:aee6151561422756b764a4ae28e7f44cda5af5a9eead3cc9985112b1de8d8e0d | [kind release notes](https://github.com/kubernetes-sigs/kind/releases), checked 2026-12-30 | Release tag and linux/amd64 binary digest verified |
| kindest/node | v1.37.0 | sha256:a1ed56cfb0e7b93589bdf97c8cd566405a265939e3620fc4f5de89adff580ae5 | [kind release notes](https://github.com/kubernetes-sigs/kind/releases), checked 2026-12-30 | Release image reference verified |
| kubectl | v1.37.4 | sha256:dbb78632a3ce9f64c5dbe98bf4200d3063ef67f806745cdf95caf0e1497f4ca8 | Kubernetes release channel stable-1.37, checked 2026-12-30 | Within one minor version of Kubernetes v1.37 |
| Prometheus | v3.13.5 | sha256:aafa9d694e6a883c02db516d9f6e5b84e14195f49a2a6456a4cca815edda72b9 | [official Prometheus image tags](https://hub.docker.com/r/prom/prometheus/tags), checked 2026-12-30 | Tag and digest resolved with `scripts/resolve-pins.sh` |
| Grafana | 13.3.2 | sha256:81556409ba48b2b922e0adb69a2511337d8ba7578f11962eefa6149a2d815101 | [official Grafana image tags](https://hub.docker.com/r/grafana/grafana/tags), checked 2026-12-30 | Candidate tag and digest resolved with `scripts/resolve-pins.sh` |
| Python base image | 3.12-slim | sha256:df5f432ededef71dda688441d1e57f631b2427541ac6cce5cf65da41745d3f76 | [official Python image tags](https://hub.docker.com/_/python/tags), checked 2026-12-30 | Tag and digest resolved with `scripts/resolve-pins.sh` |
| PyTorch CPU (Day 2) | 2.9.1 | N/A (Python package) | [PyPI torch 2.9.1](https://pypi.org/project/torch/2.9.1/), checked 2026-12-30 | Package version selected for requirements lock |
| Redis (Day 8) | 8.8.6-trixie | sha256:31a130963a44952ac344ca5e260334c491e5d69a8f93e38cd1654a2b300be0e1 | [official Redis image](https://hub.docker.com/_/redis), checked 2026-12-30 | Tag and digest resolved with `scripts/resolve-pins.sh` |
| Docker or Podman | Docker 29.10.2; Podman 5.8.11 | N/A | Host preflight, 2026-12-30 | Docker selected; Docker daemon verified |
| Host OS | Fedora Linux 44 | N/A | Host preflight, 2026-12-30 | Linux 7.3.11-200.fc44.x86_64 |

