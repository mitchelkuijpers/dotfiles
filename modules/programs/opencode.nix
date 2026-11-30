{
  inputs,
  lib,
  pkgs,
  ...
}: let
  inherit (inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}) opencode2;
  opencode = pkgs.writeShellScriptBin "opencode" ''
    exec ${lib.getExe opencode2} "$@"
  '';
in {
  home.packages = [opencode2 opencode];
}
