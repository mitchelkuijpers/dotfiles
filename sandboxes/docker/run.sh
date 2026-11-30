#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf '%s\n' 'Usage: sandbox [--rm] [--terminal] [DIRECTORY]' \
    'Start or reuse a project sandbox and print its SSH address.' \
    'DIRECTORY defaults to the current directory.' \
    'Use --terminal to open a fresh sandbox here, or --rm for a disposable session.'
}

terminal=false
sbx_args=(run)
while (( $# )); do
  case $1 in
    --rm) terminal=true; sbx_args+=(--rm) ;;
    --terminal) terminal=true ;;
    -h|--help) usage; exit 0 ;;
    --) shift; break ;;
    -*) usage >&2; exit 2 ;;
    *) break ;;
  esac
  shift
done
if [[ $# -gt 1 ]]; then
  usage >&2
  exit 2
fi

workspace=$(cd -- "${1:-$PWD}" && pwd -P)
kits="${XDG_DATA_HOME:-$HOME/.local/share}/dotfiles/docker-sandbox-kit"
require_kits() {
  if [[ ! -d "$kits/extensible-shell" || ! -d "$kits/home-shell" ]]; then
    printf '%s\n' 'Sandbox kits are missing. Run make sandbox-build in the dotfiles checkout first.' >&2
    exit 1
  fi
  # Give sbx an immutable kit reference across rebuilds of the out-link.
  kits=$(cd -- "$kits" && pwd -P)
  sbx_args+=("$kits/extensible-shell" "$workspace"
    --kit "$kits/home-shell" --kit-arg home-shell.auto_start=true)
}

if [[ $terminal == true ]]; then
  require_kits
  exec sbx "${sbx_args[@]}"
fi

# Use the canonical workspace path so projects with the same basename get distinct hosts.
project=$(printf '%s' "${workspace##*/}" | LC_ALL=C tr '[:upper:]' '[:lower:]' | LC_ALL=C tr -c 'a-z0-9-' '-')
checksum=$(printf '%s' "$workspace" | cksum)
name="sandbox-${project:0:40}-${checksum%% *}"

names=$(sbx ls -q)
if grep -Fxq -- "$name" <<<"$names"; then
  sbx run --detach --name "$name"
else
  require_kits
  sbx "${sbx_args[@]}" --detach --name "$name"
fi

endpoint="ssh://agent@${name}.sbx"
if command -v pbcopy >/dev/null && ! printf '%s' "$endpoint" | pbcopy; then
  printf '%s\n' 'Could not copy the sandbox SSH address to the clipboard.' >&2
fi
printf '%s\n' "$endpoint"
