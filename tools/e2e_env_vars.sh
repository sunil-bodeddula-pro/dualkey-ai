#!/usr/bin/env bash
# Ports and settings for the local e2e stack (tools/e2e/run.sh), shared by the host script and every container,
# which source this file too. Export a variable before running to override it.

# Helper function to get a random free port
_get_free_port() {
  python3 -c 'import socket; s=socket.socket(); s.bind(("", 0)); print(s.getsockname()[1]); s.close()'
}

# Cache file with the ports of the current e2e run, mounted into the containers so they agree with the host.
# tools/e2e/kill.sh removes it.
export _E2E_PORTS_CACHE="/tmp/dualkey_e2e_ports.sh"

if [[ -f "$_E2E_PORTS_CACHE" ]]; then
  # shellcheck disable=SC1090 # Created at runtime by set_port.
  source "$_E2E_PORTS_CACHE"
fi

# Sets a port variable once per run: from the cache, the environment, a random free port or a fixed default.
#
# Arguments:
#   $1: name of the environment variable.
#   $2: "true" for a random free port, "false" for the default in $3.
#   $3: the default port.
set_port() {
  local var_name=$1
  local is_random=$2
  local default_value=${3:-}

  {
    flock -x 200

    if grep -q "export $1=" "$_E2E_PORTS_CACHE" 2>/dev/null; then
      local line
      line=$(grep "export $1=" "$_E2E_PORTS_CACHE" 2>/dev/null | head -n1)
      eval "$line"
      return
    fi

    if [[ -z "${!var_name:-}" ]]; then
      local assigned_port
      if [[ "$is_random" == "true" ]]; then
        assigned_port=$(_get_free_port)
      else
        assigned_port=$default_value
      fi
      export "$var_name"="$assigned_port"
      echo "export $var_name=$assigned_port" >>"$_E2E_PORTS_CACHE"
    fi
  } 200>"$_E2E_PORTS_CACHE.lock"
}

# Version string the services report in /api/v1/system-status.
export DUALKEY_VERSION="${DUALKEY_VERSION:-dev-e2e}"

# Fixed defaults chosen to run beside other local stacks: deploy/compose.yaml (console on 8080) and SeamNova's e2e
# stack (8081, 8090, 5173, 5432, 6379-6384) on the same machine.

# The Python model service (gRPC).
set_port "MODEL_SERVICE_PORT" false 50061

# The Kotlin control plane (HTTP).
set_port "CONTROL_PLANE_PORT" false 8180

# The console's Vite dev server; fixed, as the browser URL.
set_port "WEB_PORT" false 5180

export MODEL_SERVICE_TARGET="127.0.0.1:${MODEL_SERVICE_PORT}"
