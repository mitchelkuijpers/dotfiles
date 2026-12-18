{
  pkgs,
  lib,
  inputs,
  ...
}: let
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
  # Remove this override once the shared llm-agents pin includes v0.55.0.
  dockerSbx = llmAgents.docker-sbx.overrideAttrs {
    version = "0.55.0";
    src = pkgs.fetchurl {
      url = "https://github.com/docker/sbx-releases/releases/download/v0.55.0/DockerSandboxes-darwin.tar.gz";
      hash = "sha256-NvuCC3Mq7S0cRi4+G4SAxhogV56m7KYs1k1x64sEcvY=";
    };
  };
  # Kept on the Mac: codex builds a large Rust project on Linux, while
  # tuicr and terminal-browser are macOS-only.
  llmAgentsDarwinOnly = with llmAgents; [
    claude-code
    claude-desktop
    codex
    dockerSbx
    nono
    opencode2-desktop
    tuicr
    terminal-browser
  ];

  # Pass the shared Docker endpoint to the child after nono applies its profile environment.
  nonoColimaArgs = ''
    docker_socket="$HOME/.colima/default/docker.sock"
    docker_args=()
    if [ -S "$docker_socket" ]; then
      docker_args=(--allow-unix-socket "$docker_socket")
    fi
  '';

  nonoPi = pkgs.writeShellScriptBin "nono-pi" ''
    ${nonoColimaArgs}
    exec env HERDR_AGENT=pi ${lib.getExe llmAgents.nono} run --silent --profile pi --allow-cwd "''${docker_args[@]}" -- \
      /usr/bin/env DOCKER_HOST="unix://$docker_socket" pi "$@"
  '';

  nonoClaude = pkgs.writeShellScriptBin "nono-claude" ''
    ${nonoColimaArgs}
    exec env HERDR_AGENT=claude ${lib.getExe llmAgents.nono} run --silent --profile claude --allow-cwd "''${docker_args[@]}" -- \
      /usr/bin/env DOCKER_HOST="unix://$docker_socket" claude "$@"
  '';

  nonoOpencode = pkgs.writeShellScriptBin "nono-opencode" ''
    ${nonoColimaArgs}
    exec env SHELL=/bin/bash HERDR_AGENT=opencode ${lib.getExe llmAgents.nono} run --silent --profile opencode --allow-cwd "''${docker_args[@]}" -- \
      /usr/bin/env DOCKER_HOST="unix://$docker_socket" opencode2 --auto "$@"
  '';

  # Workstation/work extras that agent VMs deliberately skip, both to keep
  # bootstraps lean (several GiB of downloads) and because they're useless
  # there:
  #   mkcert            - local TLS is Mac-side
  #   kubectl/k9s/helm  - no kubeconfig on VMs (Decision 3)
  #   qemu              - shellbox/exe.dev don't allow nested virt
  #   terraform         - work infra tooling
  #   jdk/clojure/etc   - Solution Studio languages
  #   ffmpeg            - Solution Studio media pipeline
  workstationExtras = with pkgs; [
    mkcert
    zig
    terraform
    terraform-ls

    # Avisi Cloud
    kubernetes-helm

    # Entrance
    kubectl
    awscli2
    k9s

    qemu

    # Clojure
    clojure
    clojure-lsp
    babashka
    bbin
    clj-kondo
    cljfmt

    # Java (LTS)
    jdk21
    maven

    # Kotlin
    kotlin

    # Solution Studio
    ffmpeg
  ];
in {
  imports = [../programs/opencode.nix];
  # Node/Go/Python toolchains are managed by mise per-project, not Nix.
  # Keep pnpm available for Pi's npmCommand on both Mac and agent VMs.
  home.packages =
    (with pkgs; [
      coreutils
      fd
      gh
      git-crypt
      gnused
      gnutar
      jq
      neovim
      pnpm
      ripgrep
      sd
      shellcheck
      tmuxinator
      tree
      wget
      yq
      gnugrep
      skopeo

      #Fish
      fishPlugins.bass
      fishPlugins.z

      # Docker
      docker
      docker-credential-helpers

      glab
    ])
    # macOS-only tools (nono sandbox wrappers reference ~/.config/nono
    # profiles that only exist on the Mac).
    ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [nonoPi nonoClaude nonoOpencode]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin (with pkgs; [
      terminal-notifier
      freelens-bin
    ])
    ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin workstationExtras
    ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin llmAgentsDarwinOnly
    ++ [llmAgents.hunk];
}
