#!/usr/bin/env bash
# The Python model service under ibazel in the bazel-base container: editing its sources or the protos rebuilds and
# restarts it. Started by the `model-service` service in tools/e2e/docker_compose.yml.
set -euo pipefail
echo "### Starting the model service with ibazel ###"
cd /workspace
# shellcheck source=/dev/null
source tools/e2e_env_vars.sh
# shellcheck source=/dev/null
source docker/e2e_local/bazel_service.sh model_service
exec /usr/local/bin/ibazel run //services/model_service:server
