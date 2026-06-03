#!/usr/bin/env bash
set -euo pipefail

# clone_from_github.sh
# Usage: ./clone_from_github.sh <repo> [dest] [branch]
# <repo> can be:
#  - full clone URL (https://.../.git or git@github.example:group/project.git)
#  - short path group/project (assumes github.com)
# Environment:
#  - github_TOKEN: optional personal access token for private repos (used for HTTPS)
#  - USE_SSH=1: force SSH cloning (requires configured SSH key)
#  - DEPTH: optional number for shallow clone (defaults to full clone)

if [ "$#" -lt 1 ]; then
  echo "Usage: $0 <repo> [dest] [branch]"
  exit 2
fi

repo_arg="$1"
dest="${2:-}"
branch="${3:-}"

default_host="github.com"

# Build clone URL if short path provided
if [[ "$repo_arg" != *"://" && "$repo_arg" != *@* && "$repo_arg" != */*.git ]]; then
  repo_arg="${repo_arg}.git"
fi

if [[ "$repo_arg" != *"://" && "$repo_arg" != *@* && "$repo_arg" == */*.git ]]; then
  repo_url="https://${default_host}/${repo_arg}"
else
  repo_url="$repo_arg"
fi

# Determine destination folder
if [ -z "$dest" ]; then
  # derive from repo name
  dest=$(basename -s .git "$repo_url")
fi

# Inject token for HTTPS if provided and URL is https
if [ -n "${github_TOKEN:-}" ] && [[ "$repo_url" == https://* ]] && [ "${USE_SSH:-0}" != "1" ]; then
  # insert oauth2 token into https://host/... -> https://oauth2:token@host/...
  repo_url="${repo_url/https:\/\//https://oauth2:${github_TOKEN}@}"
fi

# Prepare git clone args
clone_args=("clone")
if [ -n "${branch}" ]; then
  clone_args+=("--branch" "$branch")
fi
if [ -n "${DEPTH:-}" ]; then
  clone_args+=("--depth" "$DEPTH")
fi
clone_args+=("$repo_url" "$dest")

echo "Cloning $repo_url -> $dest"

git "${clone_args[@]}"

echo "Cloned into $dest"
