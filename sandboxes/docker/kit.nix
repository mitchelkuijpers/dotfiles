{pkgs}: let
  inherit (pkgs.lib) fileset;
  configSource = fileset.toSource {
    root = ../..;
    # The kit builder only needs the Docker Sandbox configuration and its inputs.
    fileset = fileset.unions [
      ../../flake.nix
      ../../flake.lock
      ../../hosts/docker-sandbox/home.nix
      ../../modules/programs/fish-shared.nix
      ../../modules/programs/fzf.nix
      ../../modules/programs/opencode.nix
      ../../modules/programs/pi-shared.nix
      ../../modules/programs/rex.nix
      ../../modules/programs/starship.nix
      ../../assets/rex/init.lua
    ];
  };
in
  pkgs.runCommandLocal "docker-sandbox-kit" {} ''
    mkdir -p "$out/extensible-shell" "$out/home-shell/config"
    cp ${./extensible-shell}/extensible-shell.{yaml,dockerfile} "$out/extensible-shell/"
    cp ${./home-shell}/home-shell.{yaml,dockerfile} "$out/home-shell/"
    cp -R ${configSource}/. "$out/home-shell/config/"
  ''
