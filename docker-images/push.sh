#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TAG_FILE="${SCRIPT_DIR}/.build-tag"
IMAGE_PREFIX="ai-red-teaming"
REGISTRY="${REGISTRY:-}"

usage() {
  cat <<EOF
Usage:
  ./push.sh all [tag]
  ./push.sh <image>[:tag] [<image>[:tag] ...]
  ./push.sh <image> <tag>

Examples:
  ./push.sh all v1
  ./push.sh pythonEnv dev
  ./push.sh pythonEnv:dev anotherImage:v2
  REGISTRY=registry.example.com/team ./push.sh all v1

Notes:
  - "all" pushes every Dockerfile.* image except Dockerfile.template.
  - If "all" is run without a tag, the tag is read from .build-tag.
  - Set REGISTRY to retag and push images to a registry or namespace.
EOF
}

default_tag() {
  if [[ -f "${TAG_FILE}" ]]; then
    tr -d '[:space:]' < "${TAG_FILE}"
  else
    printf 'latest'
  fi
}

dockerfile_for() {
  local image_key="$1"
  printf '%s/Dockerfile.%s' "${SCRIPT_DIR}" "${image_key}"
}

image_name_for() {
  local image_key="$1"
  local dashed

  dashed="$(printf '%s' "${image_key}" | sed -E 's/([a-z0-9])([A-Z])/\1-\2/g' | tr '[:upper:]' '[:lower:]')"
  printf '%s-%s' "${IMAGE_PREFIX}" "${dashed}"
}

remote_image_for() {
  local image_name="$1"

  if [[ -n "${REGISTRY}" ]]; then
    printf '%s/%s' "${REGISTRY%/}" "${image_name}"
  else
    printf '%s' "${image_name}"
  fi
}

push_image() {
  local image_key="$1"
  local tag="$2"
  local dockerfile
  local image_name
  local local_ref
  local remote_ref

  dockerfile="$(dockerfile_for "${image_key}")"
  image_name="$(image_name_for "${image_key}")"
  local_ref="${image_name}:${tag}"
  remote_ref="$(remote_image_for "${image_name}"):${tag}"

  if [[ ! -f "${dockerfile}" ]]; then
    echo "No Dockerfile found for '${image_key}' at ${dockerfile}" >&2
    return 1
  fi

  if [[ "${local_ref}" != "${remote_ref}" ]]; then
    docker tag "${local_ref}" "${remote_ref}"
  fi

  docker push "${remote_ref}"
  echo "Pushed ${remote_ref}"
}

push_all() {
  local tag="$1"
  local dockerfile
  local image_key
  local found=0

  for dockerfile in "${SCRIPT_DIR}"/Dockerfile.*; do
    [[ -e "${dockerfile}" ]] || continue
    [[ "$(basename "${dockerfile}")" == "Dockerfile.template" ]] && continue

    found=1
    image_key="${dockerfile##*.}"
    push_image "${image_key}" "${tag}"
  done

  if [[ "${found}" -eq 0 ]]; then
    echo "No pushable Dockerfile.* images found." >&2
    return 1
  fi
}

main() {
  if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    usage
    exit 0
  fi

  if [[ "${1:-all}" == "all" ]]; then
    push_all "${2:-$(default_tag)}"
    exit 0
  fi

  if [[ "$#" -eq 2 && "$2" != *:* ]]; then
    push_image "$1" "$2"
    exit 0
  fi

  local spec
  local image_key
  local tag

  for spec in "$@"; do
    if [[ "${spec}" != *:* ]]; then
      echo "Missing tag for '${spec}'. Use '${spec}:tag' or './push.sh ${spec} tag'." >&2
      usage >&2
      exit 1
    fi

    image_key="${spec%%:*}"
    tag="${spec#*:}"

    if [[ -z "${image_key}" || -z "${tag}" ]]; then
      echo "Invalid image spec '${spec}'. Expected <image>:<tag>." >&2
      exit 1
    fi

    push_image "${image_key}" "${tag}"
  done
}

main "$@"
