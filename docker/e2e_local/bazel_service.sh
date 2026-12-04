#!/usr/bin/env bash
# Shared by the backend runners: gives each service its own Bazel output base inside the container and keeps
# Bazel's convenience symlinks out of the repository (they would point at container-only paths on the host).
#
# Usage (sourced): source docker/e2e_local/bazel_service.sh <output-base-name>
output_base_name="$1"
printf '%s\n' \
  "startup --output_base=/home/dualkey/.cache/bazel/${output_base_name}" \
  "build --symlink_prefix=/" \
  >/home/dualkey/.bazelrc
