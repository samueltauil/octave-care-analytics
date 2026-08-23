#!/usr/bin/env bash
# Installs GNU Octave on macOS/Linux and verifies headless figure export.
#   bash scripts/setup.sh
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"

if ! command -v octave-cli >/dev/null 2>&1; then
  echo "Installing GNU Octave..."
  if command -v brew >/dev/null 2>&1; then
    brew install octave gnuplot
  elif command -v apt-get >/dev/null 2>&1; then
    sudo apt-get update
    sudo apt-get install -y --no-install-recommends octave gnuplot-nox
  elif command -v dnf >/dev/null 2>&1; then
    sudo dnf install -y octave gnuplot
  else
    echo "No supported package manager found. Install Octave from https://octave.org" >&2
    exit 1
  fi
fi

# gnuplot is required: it is the only toolkit octave-cli can print from headlessly.
if ! command -v gnuplot >/dev/null 2>&1; then
  echo "warning: gnuplot not found -- headless figure export will fail." >&2
fi

echo "octave-cli: $(command -v octave-cli)"
octave-cli --version | head -n 1

echo
echo "Running the test suite..."
octave-cli --no-gui --norc --quiet "$repo/tests/run_tests.m"

echo
echo "Ready. Set OCTAVE_BIN if the canvas extension cannot find Octave."
