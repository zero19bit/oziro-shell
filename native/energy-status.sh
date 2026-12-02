#!/usr/bin/env bash
# Read-only service detection. Never starts or stops services.
set -u
export LC_ALL=C
for unit in power-profiles-daemon.service tuned-ppd.service tuned.service tlp.service auto-cpufreq.service system76-power.service; do
  state="$(timeout -k 1s 3s systemctl is-active "$unit" 2>/dev/null)" || true
  case "$state" in active|activating|reloading|inactive|failed|deactivating) ;; *) state=unknown;; esac
  printf '%s: %s\n' "$unit" "$state"
done
dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)" || exit 1
python -I "$dir/power-provider.py" status
