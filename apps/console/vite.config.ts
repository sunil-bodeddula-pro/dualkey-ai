import {defineConfig} from 'vite';

// The console calls the control plane under /api. In development Vite forwards those calls to the
// control plane on :8080 (`bazel run //services/control_plane:server`).
export default defineConfig({
  server: {
    proxy: {
      '/api': 'http://localhost:8080',
    },
  },
});
