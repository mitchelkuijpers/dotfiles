{
  config,
  inputs,
  pkgs,
  ...
}: let
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
  magpieVersion = "0.1.4811";
  magpieRelease =
    {
      aarch64-linux = {
        arch = "arm64";
        hash = "sha256-ZgruWs/U+XylFUSZBRRSUAFtms49a0CvcqvgoMlhAq8=";
      };
      x86_64-linux = {
        arch = "amd64";
        hash = "sha256-eUK4Ynl6sPLjFCw76xfPizF92PcQQ3Aeebim9/sJXA8=";
      };
    }.${
      pkgs.stdenv.hostPlatform.system
    };
  magpie =
    pkgs.runCommand "magpie-${magpieVersion}" {
      src = pkgs.fetchurl {
        url = "https://github.com/yetone/magpie/releases/download/v${magpieVersion}/magpie-cli-linux-${magpieRelease.arch}";
        inherit (magpieRelease) hash;
      };
      meta.mainProgram = "magpie";
    } ''
      install -Dm755 "$src" "$out/bin/magpie"
    '';
in {
  imports = [
    inputs.rex.homeManagerModules.default
    ../../modules/programs/fish-shared.nix
    ../../modules/programs/fzf.nix
    ../../modules/programs/opencode.nix
    ../../modules/programs/pi-shared.nix
    ../../modules/programs/rex.nix
    ../../modules/programs/starship.nix
  ];

  programs.rex = {
    enable = true;
    sshGuard = false;
  };

  manual.manpages.enable = false;
  systemd.user.enable = false;

  home = {
    username = "agent";
    homeDirectory = "/home/agent";
    stateVersion = "24.11";
    # Rex's SSH connector also looks here when the login profile is not on PATH.
    file.".local/bin/rex".source = "${config.programs.rex.package}/bin/rex";
    packages = [
      pkgs.neovim
      pkgs.fd
      pkgs.ripgrep
      llmAgents.hunk
      llmAgents.codex
      magpie
    ];
  };
}
