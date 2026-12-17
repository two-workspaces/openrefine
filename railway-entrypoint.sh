#!/usr/bin/env bash
# Railway wrapper for OpenRefine: a password in front, the workspace on the volume,
# and a Java heap that fits the service's memory limit.
set -euo pipefail

notice() {
  echo "railway-entrypoint: $1" >&2
  echo "railway-entrypoint: serving a notice page until the variable is fixed" >&2
  exec caddy run --config /opt/railway/Caddyfile.notice --adapter caddyfile
}

export PORT="${PORT:-8080}"
REFINE_USERNAME="${REFINE_USERNAME:-admin}"
REFINE_PASSWORD="${REFINE_PASSWORD:-}"
DATA_DIR="${REFINE_DATA_DIR:-/data}"

[[ "$REFINE_USERNAME" =~ ^[A-Za-z0-9._-]{1,64}$ ]] \
  || notice "REFINE_USERNAME must be 1-64 letters, digits, dots, dashes or underscores"
[[ ${#REFINE_PASSWORD} -ge 12 ]] \
  || notice "REFINE_PASSWORD must be at least 12 characters"
[[ "$REFINE_PASSWORD" =~ ^[^[:space:]]+$ ]] \
  || notice "REFINE_PASSWORD must not contain spaces"

# Heap: an explicit REFINE_MEMORY wins. Otherwise half the container's memory limit or
# the limit less 384M, whichever is larger, between 160M and 2G. That leaves room for
# metaspace, threads and Caddy (measured ~185M at 0.5 GB, ~250M at 1 GB).
if [[ -n "${REFINE_MEMORY:-}" ]]; then
  [[ "$REFINE_MEMORY" =~ ^[0-9]+[MmGg]$ ]] \
    || notice "REFINE_MEMORY must be a size such as 768M or 2G"
else
  limit=""
  if [[ -r /sys/fs/cgroup/memory.max ]]; then
    limit=$(cat /sys/fs/cgroup/memory.max)
  elif [[ -r /sys/fs/cgroup/memory/memory.limit_in_bytes ]]; then
    limit=$(cat /sys/fs/cgroup/memory/memory.limit_in_bytes)
  fi
  if [[ "$limit" =~ ^[0-9]+$ ]] && (( limit < 1 << 40 )); then
    mib=$(( limit / 1024 / 1024 ))
    heap=$(( mib / 2 ))
    (( mib - 384 > heap )) && heap=$(( mib - 384 ))
    (( heap < 160 )) && heap=160
    (( heap > 2048 )) && heap=2048
  else
    heap=1024
  fi
  REFINE_MEMORY="${heap}M"
fi
export REFINE_MEMORY REFINE_MIN_MEMORY="${REFINE_MIN_MEMORY:-64M}"
# Serial GC hands unused heap back and keeps a small service small.
# (The refine launcher passes JAVA_OPTIONS as a single argument, so use the JVM's own variable.)
export JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:--XX:+UseSerialGC -XX:MaxMetaspaceSize=192m -XX:ReservedCodeCacheSize=64m -Xss512k}"
# Save changed projects every 2 minutes (upstream: 5), so a crash loses little.
export REFINE_AUTOSAVE_PERIOD="${REFINE_AUTOSAVE_PERIOD:-2}"
echo "railway-entrypoint: Java heap $REFINE_MEMORY, workspace $DATA_DIR"

mkdir -p "$DATA_DIR"
export REFINE_USERNAME
REFINE_PASSWORD_HASH=$(caddy hash-password --plaintext "$REFINE_PASSWORD")
export REFINE_PASSWORD_HASH
unset REFINE_PASSWORD

./refine -c /opt/railway/railway.ini -i 127.0.0.1 -p 3333 -d "$DATA_DIR" \
  -x refine.headless=true run &
refine_pid=$!
caddy run --config /opt/railway/Caddyfile --adapter caddyfile &
caddy_pid=$!

# On a redeploy Railway sends SIGTERM: let OpenRefine save the workspace first.
shutdown() {
  kill -TERM "$caddy_pid" 2>/dev/null || true
  kill -TERM "$refine_pid" 2>/dev/null || true
  wait "$refine_pid" 2>/dev/null || true
  exit 0
}
trap shutdown TERM INT

set +e
wait -n "$refine_pid" "$caddy_pid"
status=$?
echo "railway-entrypoint: a process exited ($status), stopping" >&2
kill -TERM "$caddy_pid" "$refine_pid" 2>/dev/null
wait
exit "${status:-1}"
