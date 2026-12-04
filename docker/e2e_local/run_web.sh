#!/usr/bin/env bash
# The console in the e2e stack: Vite's dev server, proxying /api to the control plane on CONTROL_PLANE_PORT
# (apps/console/vite.config.ts). The repository is bind-mounted, so editing a source hot-reloads the page.
# Started by tools/e2e/docker_compose.yml once the control plane is healthy.
set -euo pipefail
echo "### Starting the console (Vite dev server) ###"
cd /workspace
# shellcheck source=/dev/null
source tools/e2e_env_vars.sh
# node_modules lives in the bind-mounted repository; this installs only what differs from pnpm-lock.yaml.
pnpm install --frozen-lockfile
exec pnpm --filter @dualkey/console exec vite --host 127.0.0.1 --port "${WEB_PORT}" --strictPort
