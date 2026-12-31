# Runs OpenCode in the opencode-local nono profile.
#
#   nono-opencode [args...]      start OpenCode here
#   nono-opencode login claude   normal `claude auth login`, once, for the sandbox
#   nono-opencode login chatgpt  ChatGPT device-code login, once, for the sandbox
#   nono-opencode shell          Bash in the same sandbox, for debugging
#   nono-opencode doctor         check the sandbox on this Mac
#
# modules/programs/nono-opencode.nix sets NONO_BIN and NONO_OPENCODE_DOCTOR.
set -euo pipefail

root="$HOME/.local/share/nono-opencode"
# nono only grants paths that exist, and the PTY helper insists on a private directory.
mkdir -p "$root"/{config,data,state,claude,tmp,cache/blood,"pty/opencode-pty-$UID"}
chmod 700 "$root" "$root/pty/opencode-pty-$UID"
# Without this variable nono refuses to load the OpenCode API key route.
export OPENCODE_API_KEY="${OPENCODE_API_KEY:-unset}"

opencode_bin="$(command -v opencode || true)"
[ -n "$opencode_bin" ] || opencode_bin="$HOME/.opencode/bin/opencode"
if [ ! -x "$opencode_bin" ]; then
  echo "nono-opencode: opencode not found; install it with the upstream installer" >&2
  exit 1
fi

# The account ID is not a secret, but the sandbox cannot read it from the placeholder token.
if [ -z "${NONO_OPENCODE_CHATGPT_ACCOUNT_ID:-}" ] && [ -r "$HOME/.local/share/opencode/opencode.db" ] && [ -x /usr/bin/sqlite3 ]; then
  NONO_OPENCODE_CHATGPT_ACCOUNT_ID="$(/usr/bin/sqlite3 -readonly "$HOME/.local/share/opencode/opencode.db" \
    "select json_extract(value, '\$.metadata.accountID') from credential where integration_id = 'openai' and active = 1 limit 1" 2>/dev/null || true)"
fi
export NONO_OPENCODE_CHATGPT_ACCOUNT_ID="${NONO_OPENCODE_CHATGPT_ACCOUNT_ID:-}"

run_args=(run --silent --profile opencode-local --allow-cwd)
sandbox() { env SHELL=/bin/bash HERDR_AGENT=opencode "$NONO_BIN" "${run_args[@]}" "$@"; }

case "${1:-}" in
  login)
    # LaunchServices lets the login page open in your browser. Only login gets it.
    case "${2:-}" in
      claude)
        sandbox --allow-launch-services -- claude auth login
        sandbox -- "$opencode_bin" --standalone auth login claude-agent
        ;;
      chatgpt)
        sandbox --allow-launch-services -- "$opencode_bin" --standalone auth login openai --method chatgpt-headless
        ;;
      *)
        echo "usage: nono-opencode login claude|chatgpt" >&2
        exit 2
        ;;
    esac
    ;;
  shell)
    sandbox --allow-gpu -- /bin/bash --noprofile --norc
    ;;
  doctor)
    export NONO_BIN OPENCODE_BIN="$opencode_bin"
    exec /bin/bash "$NONO_OPENCODE_DOCTOR"
    ;;
  *)
    docker_socket="$HOME/.colima/default/docker.sock"
    docker_args=()
    [ ! -S "$docker_socket" ] || docker_args=(--allow-unix-socket "$docker_socket")
    # --standalone is essential: without it the client uses the shared OpenCode
    # service, which runs its tools outside this sandbox.
    # OpenCode must be the direct entry command: nono can refuse it when it is
    # started indirectly (through env), so DOCKER_HOST goes in via the allowlist.
    exec env SHELL=/bin/bash HERDR_AGENT=opencode DOCKER_HOST="unix://$docker_socket" \
      "$NONO_BIN" "${run_args[@]}" --allow-gpu ${docker_args[@]+"${docker_args[@]}"} -- \
      "$opencode_bin" --standalone --auto "$@"
    ;;
esac
