# Sandboxed OpenCode: the nono profile, OpenCode's sandbox-only config and the
# nono-opencode launcher. The profile extends the shared fragments below, which
# the hand-kept pi and claude profiles in ~/.config/nono/profiles also use.
{
  pkgs,
  lib,
  inputs,
  ...
}: let
  inherit (inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}) nono;
  nonoOpencode = pkgs.writeShellScriptBin "nono-opencode" ''
    export NONO_BIN=${lib.getExe nono}
    export NONO_OPENCODE_DOCTOR=${../../assets/nono/doctor.sh}
    ${builtins.readFile ../../assets/nono/nono-opencode.sh}
  '';

  # git-worktree extends git.
  fragments = ["env-allowlist" "git" "git-worktree" "hunk" "mise" "multiplexers"];
  fragmentFiles = lib.listToAttrs (map (name:
    lib.nameValuePair ".config/nono/profiles/${name}.json" {
      source = ../../assets/nono/fragments + "/${name}.json";
    })
  fragments);
in {
  config = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    home.packages = [nonoOpencode];
    home.file =
      fragmentFiles
      // {
        ".config/nono/profiles/opencode-local.json".source = ../../assets/nono/opencode-local.json;
        ".local/share/nono-opencode/config/opencode.jsonc".source = ../../assets/nono/opencode.jsonc;
      };
  };
}
