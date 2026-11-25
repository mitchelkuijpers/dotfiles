{
  config,
  pkgs,
  lib,
  ...
}: let
  # SSH signing is Mac-only: agent VMs deliberately get no personal keys.
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  signingKey = "${config.home.homeDirectory}/.ssh/avisi.pub";
  allowedSignersFile = "${config.xdg.configHome}/git/allowed_signers";
  email = "mitchel.kuijpers@avisi.nl";
in {
  programs.git = {
    enable = true;

    # Git 2.56.1 carries the Nov 2026 security fixes. Scope the override to
    # the installed CLI so nixpkgs packages can reuse their cached builds.
    package = lib.mkIf (lib.versionOlder pkgs.git.version "2.56.1") (pkgs.git.overrideAttrs (old: {
      version = "2.56.1";
      src = pkgs.fetchurl {
        url = "https://www.kernel.org/pub/software/scm/git/git-2.56.1.tar.xz";
        hash = "sha256-8LC/iSZLm9LhxkA2PnUpZDmJ2nYoFgBHPFB0XNNKYH8=";
      };
      # The Darwin Unicode filename fix is included in 2.56.1.
      patches =
        builtins.filter (
          p: !(lib.hasInfix "darwin-unicode-filename-fix" (p.name or (toString p)))
        )
        old.patches;
    }));

    settings = {
      user.name = "Mitchel Kuijpers";
      user.email = email;
      push.autoSetupRemote = true;
      gpg = {
        format = lib.mkIf isDarwin "ssh";
        # Git only needs this for verification (git log --show-signature, %G?).
        "ssh".allowedSignersFile = lib.mkIf isDarwin allowedSignersFile;
      };
    };

    signing = lib.mkIf isDarwin {
      key = signingKey;
      signByDefault = true;
    };

    ignores = [
      ".DS_Store"
      ".lsp/"
      ".sidecar/"
    ];
  };

  # Derive the allowed-signers file from the machine's actual local key instead
  # of checking in a machine-specific public key. Keeps the config portable
  # across Macs while still pointing git at a stable XDG path.
  home.activation.gitAllowedSigners = lib.mkIf isDarwin (
    lib.hm.dag.entryAfter ["writeBoundary"] ''
      key=${lib.escapeShellArg signingKey}
      if [ -f "$key" ]; then
        ${pkgs.coreutils}/bin/mkdir -p ${lib.escapeShellArg (builtins.dirOf allowedSignersFile)}
        ${pkgs.coreutils}/bin/printf '%s %s\n' ${lib.escapeShellArg email} "$(${pkgs.coreutils}/bin/cat "$key")" > ${lib.escapeShellArg allowedSignersFile}
      fi
    ''
  );
}
