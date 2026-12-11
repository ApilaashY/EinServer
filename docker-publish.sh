#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./docker-publish.sh [PLATFORMS]

Build and push ghcr.io/apilaashy/einserver:latest. Log in to GHCR first:
  docker login ghcr.io
  ./docker-publish.sh

By default, the image supports linux/amd64 and linux/arm64. Optionally select
different target architecture(s), for example:
  ./docker-publish.sh linux/arm64
Multi-platform builds require a Buildx builder with support for both platforms,
using native nodes or QEMU emulation. Check yours with:
  docker buildx inspect --bootstrap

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
platforms="${1:-linux/amd64,linux/arm64}"
build_args=(buildx build --push --tag "$image" --platform "$platforms")

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
docker "${build_args[@]}" "$script_dir"

echo "Published $image"
