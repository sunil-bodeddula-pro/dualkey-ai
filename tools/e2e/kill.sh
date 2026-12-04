#!/usr/bin/env bash
# Stop the Dualkey local e2e stack. --project-name ensures only this stack is touched, never any other
# docker compose project on the machine.
set -euo pipefail

cd "$(dirname "$0")/../.."
# The compose file names the container user by these; `down` only needs them set.
PROJECT_ROOT=$(pwd)
HOST_ID=$(id -u)
HOST_GID=$(id -g)
export PROJECT_ROOT HOST_ID HOST_GID
# The ports the compose file interpolates (from this run's cache, or the defaults).
# shellcheck source=/dev/null
source tools/e2e_env_vars.sh

echo "### Stopping dualkey-e2e stack ###"
docker compose \
  -f tools/e2e/docker_compose.yml \
  --project-name dualkey-e2e \
  down --timeout 15 || true

# Clear the e2e port cache so a fresh run reassigns ports.
rm -f /tmp/dualkey_e2e_ports.sh /tmp/dualkey_e2e_ports.sh.lock

echo "### dualkey-e2e stack stopped ###"
