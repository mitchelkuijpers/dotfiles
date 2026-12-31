{
  imports = [
    ./base.nix
    ../modules/common/packages.nix
    ../modules/services/colima.nix
    ../modules/common/agent-environment.nix

    ../modules/programs/mise.nix
    ../modules/programs/direnv.nix
    ../modules/programs/fzf.nix
    ../modules/programs/starship.nix
    ../modules/programs/herdr.nix
    ../modules/programs/rex.nix
    ../modules/programs/pi.nix
    ../modules/programs/nono-opencode.nix
  ];
}
