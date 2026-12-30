#!/usr/bin/env bash
set -euo pipefail

hard_fail=0
printf 'Host preflight (read-only; no settings will be changed)\n'

engine=''
if command -v docker >/dev/null 2>&1; then
  docker_version="$(docker --version 2>&1 || true)"
  printf 'docker CLI: %s\n' "${docker_version:-version query failed}"
  if [[ "$docker_version" =~ [Pp]odman ]]; then
    printf 'Container engine: docker command is a Podman shim.\n'
    engine='podman-shim'
  else
    engine='docker'
  fi
fi
if command -v podman >/dev/null 2>&1; then
  podman_version="$(podman --version 2>&1 || true)"
  printf 'podman: %s\n' "${podman_version:-version query failed}"
  [[ -n "$engine" ]] || engine='podman'
fi
if [[ -z "$engine" ]]; then
  printf 'ERROR: neither Docker nor Podman was found.\n' >&2
  hard_fail=1
else
  printf 'Selected runtime candidate: %s\n' "$engine"
fi

report_tool_version() {
  local tool="$1"
  shift
  if command -v "$tool" >/dev/null 2>&1; then
    printf '%s: ' "$tool"
    "$@" 2>&1 | head -n 1 || true
  else
    printf '%s: not installed\n' "$tool"
  fi
}

report_tool_version kind kind version
report_tool_version kubectl kubectl version --client
report_tool_version skopeo skopeo --version
report_tool_version jq jq --version

if [[ -r /proc/meminfo ]]; then
  available_bytes="$(awk '/^MemAvailable:/ { print $2 * 1024 }' /proc/meminfo)"
  if [[ "$available_bytes" =~ ^[0-9]+$ ]]; then
    available_gib="$(awk -v bytes="$available_bytes" 'BEGIN { printf "%.1f", bytes / (1024 * 1024 * 1024) }')"
    printf 'Available RAM: %s GiB\n' "$available_gib"
    if (( available_bytes < 6 * 1024 * 1024 * 1024 )); then
      printf 'WARNING: available RAM is below 6 GiB.\n'
    fi
  else
    printf 'Available RAM: unable to read MemAvailable.\n'
  fi
else
  printf 'Available RAM: /proc/meminfo unavailable.\n'
fi

available_kib="$(df -Pk . | awk 'NR == 2 { print $4 }')"
if [[ "$available_kib" =~ ^[0-9]+$ ]]; then
  available_disk_bytes=$((available_kib * 1024))
  available_disk_gib="$(awk -v bytes="$available_disk_bytes" 'BEGIN { printf "%.1f", bytes / (1024 * 1024 * 1024) }')"
  printf 'Available disk at repository: %s GiB\n' "$available_disk_gib"
  if (( available_disk_bytes < 20 * 1024 * 1024 * 1024 )); then
    printf 'WARNING: available disk is below 20 GiB.\n'
  fi
else
  printf 'Available disk: unable to read df output.\n'
fi

if [[ -f /sys/fs/cgroup/cgroup.controllers ]]; then
  printf 'Cgroup mode: v2\n'
else
  printf 'Cgroup mode: v2 marker not found (check the host configuration).\n'
fi

if command -v getenforce >/dev/null 2>&1; then
  printf 'SELinux mode: %s\n' "$(getenforce 2>/dev/null || printf 'unknown')"
elif [[ -r /sys/fs/selinux/enforce ]]; then
  if [[ "$(cat /sys/fs/selinux/enforce)" == '1' ]]; then
    printf 'SELinux mode: enforcing\n'
  else
    printf 'SELinux mode: permissive or disabled\n'
  fi
else
  printf 'SELinux mode: unable to determine\n'
fi

read_sysctl() {
  local key="$1"
  local path="/proc/sys/${key//./\/}"
  if [[ -r "$path" ]]; then
    cat "$path"
  else
    printf 'unknown\n'
  fi
}

for setting in fs.inotify.max_user_watches fs.inotify.max_user_instances; do
  current="$(read_sysctl "$setting")"
  printf '%s: %s\n' "$setting" "$current"
done
printf 'Suggested values for a multi-node kind cluster: fs.inotify.max_user_watches=524288 and fs.inotify.max_user_instances=1024.\n'
printf 'If needed, review this command with an administrator: sysctl -w fs.inotify.max_user_watches=524288 fs.inotify.max_user_instances=1024\n'

check_port() {
  local port="$1"
  local listeners=''
  if command -v ss >/dev/null 2>&1; then
    listeners="$(ss -H -ltn "sport = :$port" 2>/dev/null || true)"
  elif command -v lsof >/dev/null 2>&1; then
    listeners="$(lsof -nP -iTCP:"$port" -sTCP:LISTEN 2>/dev/null || true)"
  else
    printf 'Port %s: unable to check (install neither tool; use ss or lsof on the host).\n' "$port"
    return
  fi
  if [[ -n "$listeners" ]]; then
    printf 'Port %s: already in use.\n' "$port"
  else
    printf 'Port %s: available.\n' "$port"
  fi
}

check_port 9090
check_port 3000

exit "$hard_fail"

