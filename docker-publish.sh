#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./docker-publish.sh [PLATFORMS]

Build and push ghcr.io/apilaashy/einserver:latest. Log in to GHCR first:
  docker login ghcr.io
  ./docker-publish.sh

Optionally specify the target architecture(s), for example:
  ./docker-publish.sh linux/amd64,linux/arm64
Without PLATFORMS, Buildx uses the builder's default platform. Cross-platform
builds require a builder configured for the requested platforms.

On the other device, copy docker-pull-run.sh and .env.example, create a
.env file from .env.example, log in if the image is private, and run:
  ./docker-pull-run.sh
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if (( $# > 1 )) || { (( $# == 1 )) && [[ -z "$1" ]]; }; then
  usage >&2
  exit 2
fi

image=ghcr.io/apilaashy/einserver:latest
build_args=(buildx build --push --tag "$image")
if (( $# == 1 )); then
  build_args+=(--platform "$1")
fi

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
docker "${build_args[@]}" "$script_dir"

echo "Published $image"
