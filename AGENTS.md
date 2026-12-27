# AGENTS.md

Guidance for coding agents working in this dotfiles repository.

## Scope

- Repo type: Home Manager + Nix flake configuration
- Primary target host: `aarch64-darwin` (see `flake.nix`)
- Main Home Manager entry: `homeConfigurations.mitkuijp`

## Repository layout

- `flake.nix` - flake inputs/outputs and nixpkgs config
- `hosts/` - host-specific entrypoints (`username`, `homeDirectory`, selected profile)
- `profiles/` - profile composition (`base`, `dev`, ...)
- `modules/` - focused Home Manager modules (programs/common)
- `assets/` - linked config assets (e.g. tmuxinator files)

## Common commands

Run from repo root:

- `make switch` - apply Home Manager config
- `make build` - build activation package
- `make check` - run flake checks
- `make fmt` - format Nix files with alejandra
- `make lint` - run statix + deadnix
- `make update` - update `flake.lock`

## Docker on macOS

- The `default` Colima profile is shared by regular and sandboxed Docker clients. Its only writable Mac mount is `~/Agents`. Docker bind mounts must use paths available inside the VM.
- In sandboxed sessions, use the configured `DOCKER_HOST` or `docker --host "unix://$HOME/.colima/default/docker.sock"`. The `dka` Fish abbreviation uses the same socket.
- Use `clogs` to tail the Colima service log and `crestart` to restart the shared VM. See [the agent environment skill](assets/agent-environment/SKILL.md#docker-for-agents) for troubleshooting.

## Editing guidelines

1. Keep changes minimal and scoped.
2. Prefer module edits over host/profile edits unless behavior is host/profile-specific.
3. Do not casually bump `home.stateVersion`.
4. Preserve compatibility shims unless explicitly asked (example: tmux compatibility file in `modules/programs/tmux.nix`).
5. Keep comments that explain non-obvious behavior.
6. New `.nix` files must be `git add`-ed before `nix build`/`nix eval` can see them (flakes only read git-tracked files).

## Package management conventions

### Regular packages

- Add packages to `modules/common/packages.nix` under `home.packages`.
- If package is unfree, allow it in `flake.nix` via `config.allowUnfreePredicate`.

### AI coding agent packages

- `pi` is sourced from the flake input `numtide/llm-agents.nix`.
- `opencode` is not managed by Nix; install it with its upstream installer.
- Update Nix-managed agent versions by updating the `llm-agents` input in `flake.lock`.

## Shell-specific behavior

- Avoid reintroducing global `NPM_CONFIG_PREFIX` in `modules/common/env.nix` unless explicitly requested.

## Validation checklist for changes

When possible (on a machine with Nix available):

1. `make fmt`
2. `make lint`
3. `make build`
4. If user asked to apply config: `make switch`

If running in an environment without Nix, make static edits and clearly tell the user which commands to run locally.

## Commit hygiene

- Use small, focused commits.
- Prefer imperative commit messages.
- If user asks for split commits, separate by concern (code fix vs docs vs shell behavior).
