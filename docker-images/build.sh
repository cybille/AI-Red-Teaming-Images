#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TAG_FILE="${SCRIPT_DIR}/.build-tag"
MYSQL_SCHEMA_REPO_FILE="${SCRIPT_DIR}/.mysql-schema-repo"
IMAGE_PREFIX="ai-red-teaming"

usage() {
  cat <<EOF
Usage:
  ./build.sh all [tag]
  ./build.sh <image>[:tag] [<image>[:tag] ...]
  ./build.sh <image> <tag>

Examples:
  ./build.sh all v1
  ./build.sh pythonEnv dev
  ./build.sh pythonEnv:dev anotherImage:v2

Notes:
  - "all" builds every Dockerfile.* except Dockerfile.template.
  - If "all" is run without a tag, the tag is read from .build-tag.
  - Passing a tag to "all" stores that tag in .build-tag for later reuse.
  - The `pythonEnv` image is optional and is skipped by default when
    running `./build.sh all`.
    To include it in an `all` build, set `INCLUDE_PYTHON_ENV=1`.
    You can also build it separately: `./build.sh pythonEnv [tag]`.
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

build_image() {
  local image_key="$1"
  local tag="$2"
  local dockerfile
  local image_name
  local build_args=()

  dockerfile="$(dockerfile_for "${image_key}")"
  image_name="$(image_name_for "${image_key}")"

  if [[ ! -f "${dockerfile}" ]]; then
    echo "No Dockerfile found for '${image_key}' at ${dockerfile}" >&2
    return 1
  fi

  if [[ "${image_key}" == "mysqlShema" ]]; then
    if [[ -z "${MYSQL_SCHEMA_REPO:-}" && -f "${MYSQL_SCHEMA_REPO_FILE}" ]]; then
      MYSQL_SCHEMA_REPO="$(tr -d '[:space:]' < "${MYSQL_SCHEMA_REPO_FILE}")"
      export MYSQL_SCHEMA_REPO
    fi

    if [[ -z "${MYSQL_SCHEMA_REPO:-}" ]]; then
      echo "MYSQL_SCHEMA_REPO is required to build '${image_key}'." >&2
      echo "Example: MYSQL_SCHEMA_REPO=https://github.com/org/repo.git ./build.sh ${image_key} ${tag}" >&2
      echo "Or store the repository URL in ${MYSQL_SCHEMA_REPO_FILE}." >&2
      return 1
    fi

    build_args+=("--build-arg" "MYSQL_SCHEMA_REPO")
    [[ -n "${MYSQL_SCHEMA_BRANCH:-}" ]] && build_args+=("--build-arg" "MYSQL_SCHEMA_BRANCH")
    [[ -n "${MYSQL_SCHEMA_SUBDIR:-}" ]] && build_args+=("--build-arg" "MYSQL_SCHEMA_SUBDIR")
  fi

  if [[ "${image_key}" == "pythonEnv" ]]; then
    [[ -n "${GIT_REPO:-}" ]] && build_args+=("--build-arg" "GIT_REPO=${GIT_REPO}")
    [[ -n "${GIT_BRANCH:-}" ]] && build_args+=("--build-arg" "GIT_BRANCH=${GIT_BRANCH}")
    [[ -n "${GIT_DEST:-}" ]] && build_args+=("--build-arg" "GIT_DEST=${GIT_DEST}")
  fi

  docker build "${build_args[@]}" -t "${image_name}:${tag}" -f "${dockerfile}" "${SCRIPT_DIR}"
  echo "Built ${image_name}:${tag} (from $(basename "${dockerfile}"))"
}

build_all() {
  local tag="$1"
  local dockerfile
  local image_key
  local found=0

  printf '%s\n' "${tag}" > "${TAG_FILE}"

  for dockerfile in "${SCRIPT_DIR}"/Dockerfile.*; do
    [[ -e "${dockerfile}" ]] || continue
    [[ "$(basename "${dockerfile}")" == "Dockerfile.template" ]] && continue

    image_key="${dockerfile##*.}"

    # Make pythonEnv optional: skip by default in "all" builds.
    # To include it, set INCLUDE_PYTHON_ENV=1 in the environment.
    if [[ "${image_key}" == "pythonEnv" && -z "${INCLUDE_PYTHON_ENV:-}" ]]; then
      continue
    fi

    found=1
    build_image "${image_key}" "${tag}"
  done

  if [[ "${found}" -eq 0 ]]; then
    echo "No buildable Dockerfile.* files found." >&2
    return 1
  fi
}

main() {
  if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
    usage
    exit 0
  fi

  if [[ "${1:-all}" == "all" ]]; then
    build_all "${2:-$(default_tag)}"
    exit 0
  fi

  # Allow building pythonEnv with the default tag when no tag is passed.
  if [[ "${1:-}" == "pythonEnv" && "$#" -eq 1 ]]; then
    build_image "pythonEnv" "$(default_tag)"
    exit 0
  fi

  if [[ "$#" -eq 2 && "$2" != *:* ]]; then
    build_image "$1" "$2"
    exit 0
  fi

  local spec
  local image_key
  local tag

  for spec in "$@"; do
    if [[ "${spec}" != *:* ]]; then
      echo "Missing tag for '${spec}'. Use '${spec}:tag' or './build.sh ${spec} tag'." >&2
      usage >&2
      exit 1
    fi

    image_key="${spec%%:*}"
    tag="${spec#*:}"

    if [[ -z "${image_key}" || -z "${tag}" ]]; then
      echo "Invalid image spec '${spec}'. Expected <image>:<tag>." >&2
      exit 1
    fi

    build_image "${image_key}" "${tag}"
  done
}

main "$@"
