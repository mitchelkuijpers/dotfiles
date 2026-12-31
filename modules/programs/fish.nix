_: {
  imports = [./fish-shared.nix];

  programs.devenv = {
    enable = true;
    enableFishIntegration = false;
  };
  programs.fish = {
    # Abbreviations expand on Enter, so any shell syntax (env vars, flags) is fine.
    shellAbbrs = {
      dka = "docker --host unix://$HOME/.colima/default/docker.sock";

      # Use the explicit nono-* commands when sandboxing coding agents. OpenCode
      # runs with Bash as its command shell to avoid Fish writing protected
      # config/history paths inside the sandbox.
    };
    interactiveShellInit = ''
      # Was needed for vite plus
      # bass source ~/.zshenv

      # Convenience aliases for local (uncommitted) project flakes.
      alias nd "nix develop path:."
      alias nb "nix build path:."
      alias nr "nix run path:."

      devenv hook fish -- --no-tui | source

      fish_add_path ~/.opencode/bin

      # Testcontainers uses DOCKER_HOST, which is set by the colima module (setDockerHost).
      # See https://java.testcontainers.org/supported_docker_environment/
    '';
  };
}
