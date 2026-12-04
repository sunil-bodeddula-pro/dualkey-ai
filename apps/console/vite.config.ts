import {defineConfig} from 'vite';

// The console calls the control plane under /api. In development Vite forwards those calls to the control plane on
// CONTROL_PLANE_PORT: 8180 in the e2e stack (tools/e2e_env_vars.sh), 8080 for `bazel run //services/control_plane:server`.
const controlPlanePort = process.env.CONTROL_PLANE_PORT ?? '8080';

export default defineConfig({
  server: {
    proxy: {
      '/api': `http://127.0.0.1:${controlPlanePort}`,
    },
  },
});
