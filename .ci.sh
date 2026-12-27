#!/bin/sh
set -eu

cd "$(dirname "$0")"
# The runner provides the prebuilt Nix package from ci.nix.
exec trace-ci
