#!/usr/bin/env bash
# Bring up Dualkey locally from source, with hot reload: the Python model service and the Kotlin control plane each
# run under ibazel in the bazel-base container (an edit rebuilds and restarts the service), and the console runs in
# Vite's dev server (an edit reloads the page), calling the control plane through Vite's /api proxy.
# Ctrl-C stops everything.
#
#   ./tools/e2e/run.sh                  # backend + console on http://127.0.0.1:5180
#   ./tools/e2e/run.sh --backend-only   # backend only (e.g. to run `pnpm console:dev` on the host yourself)
#
# Ports come from tools/e2e_env_vars.sh (override by exporting before running). The first run is slow: the dev
# images are built and each service does a cold Bazel build. For the production images, see deploy/compose.yaml.
set -euo pipefail

WITH_WEB=true
for arg in "$@"; do
  case "$arg" in
    --backend-only) WITH_WEB=false ;;
    -h | --help)
      sed -n '2,13p' "$0" | cut -c3-
      exit 0
      ;;
    *)
      echo "unknown argument: $arg (try --help)" >&2
      exit 2
      ;;
  esac
done

# Run from the repo root.
cd "$(dirname "$0")/../.."
PROJECT_ROOT=$(pwd)
export PROJECT_ROOT

if ! docker info >/dev/null 2>&1; then
  echo "✗ Docker is not running (or this user cannot reach it)." >&2
  exit 1
fi

# shellcheck source=/dev/null
source tools/e2e_env_vars.sh

# The containers run as the host user, so files they write into the repository and caches stay the host user's.
HOST_ID=$(id -u)
HOST_GID=$(id -g)
export HOST_ID HOST_GID

COMPOSE_FILE="tools/e2e/docker_compose.yml"
PROJECT_NAME="dualkey-e2e"
COMPOSE=(docker compose -f "$COMPOSE_FILE" --project-name "$PROJECT_NAME")

# ── Cleanup: stop the stack on any exit (Ctrl-C, error, normal exit) ────────
# --project-name isolates this stack, so `down` never touches other compose projects.
_STACK_RUNNING=false
LOGS_PID=""
cleanup() {
  set +e
  echo ""
  if [[ -n "$LOGS_PID" ]]; then
    kill "$LOGS_PID" 2>/dev/null
  fi
  if [[ "$_STACK_RUNNING" == "true" ]]; then
    echo "### Stopping ${PROJECT_NAME} stack (docker compose down) ###"
    "${COMPOSE[@]}" down --timeout 15
    echo "### Stack stopped ###"
  fi
}
trap cleanup EXIT

# ── Pre-flight: fail in seconds, not after a cold build ────────────────────
# Each port must be free. SO_REUSEADDR, as the servers bind: a just-stopped server's connections stay in TIME_WAIT
# for about a minute, and a plain bind fails on them although the server would start.
PORTS=("model service:${MODEL_SERVICE_PORT}" "control plane:${CONTROL_PLANE_PORT}")
if [[ "$WITH_WEB" == "true" ]]; then
  PORTS+=("console:${WEB_PORT}")
fi
for entry in "${PORTS[@]}"; do
  name="${entry%%:*}"
  port="${entry##*:}"
  if ! python3 -c "import socket; s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); s.bind(('127.0.0.1', ${port})); s.close()" 2>/dev/null; then
    echo "✗ Port ${port} (${name}) is in use. Stop whatever holds it — another run? try ./tools/e2e/kill.sh — or export a different port." >&2
    exit 1
  fi
done

# Host folders the containers mount, created here so they belong to the host user, not to root via a bind mount.
E2E_BAZEL_CACHE="$HOME/.cache/dualkey-e2e-bazel"
mkdir -p "$E2E_BAZEL_CACHE" "$HOME/.cache/dualkey-e2e-bazelisk" "$HOME/.cache/bazel-repo-cache" "$HOME/.cache/bazel-disk-cache"

# ── Stale container Bazel caches ───────────────────────────────────────────
# Bazel writes absolute symlinks naming the container's home directory into each output base. If that home ever
# changes (an older image, a renamed user), the links dangle and Bazel reports "missing input file" for files it
# thinks it has — which shows up only as a service that never becomes healthy. Cheap check: external/ at depth 2.
CONTAINER_HOME="/home/dualkey"
STALE_BASES=()
for base in model_service control_plane; do
  dir="$E2E_BAZEL_CACHE/$base/external"
  [[ -d "$dir" ]] || continue
  if find "$dir" -maxdepth 2 -type l -lname '/home/*' ! -lname "$CONTAINER_HOME/*" -print -quit 2>/dev/null | grep -q .; then
    STALE_BASES+=("$base")
  fi
done
if [[ ${#STALE_BASES[@]} -gt 0 ]]; then
  cat >&2 <<MSG

✗ Stale Bazel output bases: ${STALE_BASES[*]}

  They contain absolute symlinks to a container home other than $CONTAINER_HOME, so builds inside the container
  will fail with "missing input file". They are caches — deleting them costs one cold build:

    rm -rf ${STALE_BASES[*]/#/$E2E_BAZEL_CACHE/}

MSG
  exit 1
fi

# ── Console pre-flight ─────────────────────────────────────────────────────
if [[ "$WITH_WEB" == "true" ]]; then
  # The container shares the repository's node_modules with the host, so it must use the same pnpm store at the same
  # path: node_modules records its store (node_modules/.modules.yaml), and pnpm wants to reinstall node_modules for
  # any other store. Without a host install yet, a store of the stack's own.
  WEB_PNPM_STORE=""
  if [[ -f node_modules/.modules.yaml ]]; then
    WEB_PNPM_STORE="$(python3 -c 'import json, os, sys; print(os.path.dirname(json.load(open(sys.argv[1]))["storeDir"]))' node_modules/.modules.yaml 2>/dev/null || true)"
  fi
  WEB_PNPM_STORE="${WEB_PNPM_STORE:-$HOME/.cache/dualkey-e2e-pnpm/store}"
  mkdir -p "$WEB_PNPM_STORE"
  export WEB_PNPM_STORE
fi

# ── Dev images ─────────────────────────────────────────────────────────────
echo "### Building the dev images ###"
"${COMPOSE[@]}" build bazel-base
if [[ "$WITH_WEB" == "true" ]]; then
  "${COMPOSE[@]}" build web
fi

# ── Start ──────────────────────────────────────────────────────────────────
# depends_on starts the control plane once the model service is healthy, and the console once the control plane is.
SERVICES=(model-service control-plane)
WEB_LINE="  console        -> not started (--backend-only); run: CONTROL_PLANE_PORT=${CONTROL_PLANE_PORT} pnpm console:dev"
if [[ "$WITH_WEB" == "true" ]]; then
  SERVICES+=(web)
  WEB_LINE="  console        -> http://127.0.0.1:${WEB_PORT}   (Vite dev server, /api proxied to the control plane)"
fi
echo "### Starting ${SERVICES[*]} ###"
"${COMPOSE[@]}" up -d --remove-orphans "${SERVICES[@]}"
_STACK_RUNNING=true

cat <<MSG

### Dualkey is starting (the first run does a cold Bazel build per service — several minutes) ###
${WEB_LINE}
  control plane  -> http://127.0.0.1:${CONTROL_PLANE_PORT}/api/v1/system-status   (/healthz)
  model service  -> 127.0.0.1:${MODEL_SERVICE_PORT}   (gRPC)

Editing Kotlin, Python or proto sources rebuilds + restarts that service (ibazel); editing the console reloads the page.
Status: docker compose --project-name ${PROJECT_NAME} ps   — streaming logs; Ctrl-C stops everything.
MSG

# Stream the logs; Ctrl-C triggers the EXIT trap, which runs `down`. The follower runs in the background and the
# script waits on it: `wait` returns on a signal, whereas a foreground `logs --follow` would keep the trap from
# running when only this script is signalled (kill, a closed terminal).
"${COMPOSE[@]}" logs --follow --tail=all "${SERVICES[@]}" &
LOGS_PID=$!
wait "$LOGS_PID" || true
