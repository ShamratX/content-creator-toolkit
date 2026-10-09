#!/usr/bin/env bash
# Frees ~20 GB on GitHub's ubuntu runners by deleting preinstalled toolchains
# these jobs never use. Android builds (ML Kit + Firebase plugins) and the
# emulator's data partition otherwise exhaust the runner disk.
set -euo pipefail
df -h /
sudo rm -rf \
  /usr/share/dotnet \
  /opt/ghc /usr/local/.ghcup \
  /usr/local/share/boost \
  /usr/share/swift \
  /usr/share/miniconda \
  /usr/local/share/chromium \
  /usr/local/share/powershell \
  /opt/az /opt/microsoft /opt/google/chrome \
  /opt/hostedtoolcache/CodeQL \
  /opt/hostedtoolcache/go \
  /opt/hostedtoolcache/PyPy \
  /opt/hostedtoolcache/Ruby \
  /usr/local/lib/node_modules/@aws-cdk
sudo docker image prune --all --force > /dev/null 2>&1 || true
df -h /
