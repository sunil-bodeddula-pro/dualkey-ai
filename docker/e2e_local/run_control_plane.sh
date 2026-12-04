#!/usr/bin/env bash
# The Kotlin control plane under ibazel in the bazel-base container: editing its sources or the protos rebuilds and
# restarts it. Started by the `control-plane` service in tools/e2e/docker_compose.yml.
set -euo pipefail
echo "### Starting the control plane with ibazel ###"
cd /workspace
# shellcheck source=/dev/null
source tools/e2e_env_vars.sh
# shellcheck source=/dev/null
source docker/e2e_local/bazel_service.sh control_plane
exec /usr/local/bin/ibazel run //services/control_plane:server
