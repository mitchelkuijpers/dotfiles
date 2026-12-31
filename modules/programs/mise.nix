{
  pkgs,
  lib,
  ...
}: let
  # nixpkgs trails mise by weeks and some projects need a newer release, so pin
  # the official binary. To update, change the version and copy the matching
  # .tar.gz checksums from the release's SHASUMS256.txt.
  version = "2026.12.23";
  releases = {
    aarch64-darwin = {
      target = "macos-arm64";
      sha256 = "5c835c0f3e5705081981ab4e60eb53a7dfe9a16c92b63f3109af35c10b54ccaf";
    };
    x86_64-linux = {
      target = "linux-x64-musl";
      sha256 = "5f8884b5634a895fd188c57975950b7e75a9f3f22e343d9d32c2ccc369e08b57";
    };
    aarch64-linux = {
      target = "linux-arm64-musl";
      sha256 = "316d9ae3f00eb38fee9269716a273af5153f40442be89bc96e5809686a005327";
    };
  };
  release = releases.${pkgs.stdenv.hostPlatform.system};

  mise = pkgs.stdenvNoCC.mkDerivation {
    pname = "mise";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/jdx/mise/releases/download/v${version}/mise-v${version}-${release.target}.tar.gz";
      inherit (release) sha256;
    };
    nativeBuildInputs = [pkgs.installShellFiles];
    # Keep the released binary, and its macOS signature, untouched.
    dontFixup = true;
    installPhase = ''
      runHook preInstall
      install -Dm755 bin/mise $out/bin/mise
      installManPage man/man1/mise.1
      export HOME=$TMPDIR
      installShellCompletion --cmd mise \
        --bash <($out/bin/mise completion bash) \
        --fish <($out/bin/mise completion fish) \
        --zsh <($out/bin/mise completion zsh)
      mkdir -p $out/lib/mise
      touch $out/lib/mise/.disable-self-update
      runHook postInstall
    '';
    meta = {
      description = "Front-end to your dev env";
      homepage = "https://mise.jdx.dev";
      license = lib.licenses.mit;
      mainProgram = "mise";
      platforms = lib.attrNames releases;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  };
in {
  programs.mise = {
    enable = true;
    package = mise;
    enableFishIntegration = true;
  };
}
