#!/usr/bin/env bash
# Loads every Dualkey image into the local Docker daemon. Run with: bazel run //deploy:load_images
set -euo pipefail

# Each oci_load script finds its files through RUNFILES_DIR; point it at this binary's runfiles tree.
export RUNFILES_DIR="${RUNFILES_DIR:-$0.runfiles}"
for load_script in "$@"; do
  "$load_script"
done
