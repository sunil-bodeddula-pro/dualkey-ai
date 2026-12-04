import {defineConfig} from 'vitest/config';

// Under `bazel test` every input is a symlink into Bazel's output tree, which sits outside this folder;
// let Vite serve those files. `pnpm test` is unaffected.
const runningUnderBazel = process.env.BAZEL_TEST === '1';

export default defineConfig({
  server: runningUnderBazel ? {fs: {strict: false}} : {},
  test: {
    environment: 'jsdom',
    include: ['src/**/*.spec.{ts,tsx}'],
    watch: false,
  },
});
