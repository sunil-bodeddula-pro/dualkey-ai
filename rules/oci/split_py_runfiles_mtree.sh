#!/usr/bin/env bash
# Splits a py_binary's mtree into a third-party layer (hermetic interpreter + pip wheels) and an app layer.
#
# It also rewrites rules_python's venv interpreter links. `<runfiles>/.../_<bin>.venv/bin/python3` is a symlink
# relative to the runfiles tree (to `<runfiles>/<interpreter repo>/bin/python3`); in Bazel's output tree it
# dangles, so tar cannot read it as a file. It becomes a real symlink in the image, computed from the mtree.
#
# Usage: split_py_runfiles_mtree.sh <in.mtree> <third_party.mtree> <app.mtree>
set -euo pipefail

in_mtree="$1"
third_party_mtree="$2"
app_mtree="$3"

# The interpreter repository, e.g. rules_python++python+python_3_15_x86_64-unknown-linux-gnu.
interpreter_repo="$(grep -oE '\.runfiles/rules_python\+\+python\+python_[^/]+/bin/python3 ' "$in_mtree" | head -1 | cut -d/ -f2)"
if [[ -z "$interpreter_repo" ]]; then
  echo "split_py_runfiles_mtree: no hermetic interpreter in $in_mtree" >&2
  exit 1
fi

venv_interpreter='\.runfiles/(.+\.venv/bin/python3?(\.[0-9]+)?) .*type=file'
: >"$third_party_mtree"
: >"$app_mtree"
while IFS= read -r line; do
  if [[ "$line" =~ $venv_interpreter ]]; then
    # One "../" per directory between the link and the runfiles root.
    link_dir="${BASH_REMATCH[1]%/*}"
    up=""
    IFS=/ read -ra segments <<<"$link_dir"
    for _ in "${segments[@]}"; do up+="../"; done
    line="${line%% *} uid=0 gid=0 time=1672560000 mode=0755 type=link link=${up}${interpreter_repo}/bin/python3"
  fi
  if [[ "$line" =~ \.runfiles/rules_python\+\+ ]]; then
    printf '%s\n' "$line" >>"$third_party_mtree"
  else
    printf '%s\n' "$line" >>"$app_mtree"
  fi
done <"$in_mtree"
