#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf '%s\n' 'Usage: sandbox [--rm] [DIRECTORY]' \
    'Start a fresh Docker Sandbox in DIRECTORY (default: the current directory).' \
    'Use --rm to remove the sandbox when the session ends.'
}

sbx_args=(run)
if [[ ${1-} == --rm ]]; then
  sbx_args+=(--rm)
  shift
fi

case ${1-} in
  -h|--help) usage; exit 0 ;;
  --) shift ;;
  -*) usage >&2; exit 2 ;;
esac
if [[ $# -gt 1 ]]; then
  usage >&2
  exit 2
fi

kits="${XDG_DATA_HOME:-$HOME/.local/share}/dotfiles/docker-sandbox-kit"
if [[ ! -d "$kits/extensible-shell" || ! -d "$kits/home-shell" ]]; then
  printf '%s\n' 'Sandbox kits are missing. Run make sandbox-build in the dotfiles checkout first.' >&2
  exit 1
fi

workspace=${1:-$PWD}
if [[ $workspace != /* ]]; then
  workspace="$PWD/$workspace"
fi

exec sbx "${sbx_args[@]}" "$kits/extensible-shell" "$workspace" \
  --kit "$kits/home-shell" --kit-arg home-shell.auto_start=true
