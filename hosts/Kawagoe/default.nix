{
  config,
  pkgs,
  inputs,
  flake,
  ...
}:
{
  imports = [
    ./system.nix
    ./nixkeeper-start-runs.nix
    ./secrets.nix
    ./homebrew.nix
    ./defaults.nix
  ];

  # TEMPORARY (WA-11, docs/workarounds.md): BBEdit 16.1.1, from
  # NixOS/nixpkgs#592814 until it reaches nixos-unstable.
  #
  # TEMPORARY (WA-12, docs/workarounds.md): OpenMW on macOS, with the
  # changes from NixOS/nixpkgs#596225: MyGUI and collada-dom allowed on
  # Darwin, OpenMW linked with QtSvg and installed as apps in Applications
  # with commands in bin.
  #
  # TEMPORARY (WA-9, docs/workarounds.md): AppCleaner's zip also holds a
  # __MACOSX folder, which ends up beside the app in Applications;
  # NixOS/nixpkgs#586894 leaves it out when unpacking, as this does.
  nixpkgs.overlays = [
    (final: prev: {
      appcleaner = prev.appcleaner.overrideAttrs {
        installPhase = ''
          runHook preInstall

          mkdir -p $out/Applications
          unzip -d $out/Applications $src -x '__MACOSX/*'

          runHook postInstall
        '';
      };
      bbedit = prev.bbedit.overrideAttrs (
        finalAttrs: old: {
          version = "16.1.1";
          src = prev.fetchurl {
            url = "https://s3.amazonaws.com/BBSW-download/BBEdit_${finalAttrs.version}.dmg";
            hash = "sha256-rdiS2Bkdo6sTRRKj4ZnJDYLwf0ZeyemCzS9R8iWiqKg=";
          };
        }
      );
      collada-dom = prev.collada-dom.overrideAttrs (old: {
        meta = old.meta // {
          badPlatforms = [ ];
        };
      });
      mygui = prev.mygui.overrideAttrs (old: {
        meta = old.meta // {
          badPlatforms = [ ];
        };
      });
      openmw = prev.openmw.overrideAttrs (old: {
        postPatch = old.postPatch + ''
          # components/misc/scalableicon.cpp uses QtSvg
          substituteInPlace components/CMakeLists.txt \
            --replace-fail 'target_link_libraries(components_qt components Qt::Widgets Qt::Core)' \
              'target_link_libraries(components_qt components Qt::Widgets Qt::Core Qt::Svg)'

          # Qt only finds plugin CMake packages in qtbase's prefix
          substituteInPlace CMakeLists.txt \
            --replace-fail 'get_property(QT_QSVG_PLUGIN_PATH' \
              'find_package(Qt6QSvgPlugin REQUIRED PATHS ${final.qt6Packages.qtsvg}/lib/cmake/Qt6Gui NO_DEFAULT_PATH)
              find_package(Qt6QSvgIconPlugin REQUIRED PATHS ${final.qt6Packages.qtsvg}/lib/cmake/Qt6Gui NO_DEFAULT_PATH)
              get_property(QT_QSVG_PLUGIN_PATH'
        '';
        nativeBuildInputs = old.nativeBuildInputs ++ [ final.makeWrapper ];
        buildInputs = old.buildInputs ++ [ final.qt6Packages.qtsvg ];
        postInstall = (old.postInstall or "") + ''
          mkdir -p $out/Applications $out/bin
          mv $out/OpenMW.app $out/OpenMW-CS.app $out/Applications/
          for exe in $out/Applications/OpenMW.app/Contents/MacOS/*; do
            makeWrapper "$exe" "$out/bin/$(basename "$exe")"
          done
          makeWrapper $out/Applications/OpenMW-CS.app/Contents/MacOS/OpenMW-CS $out/bin/openmw-cs
        '';
      });
    })
  ];

  environment.systemPackages = with pkgs; [
    # keep-sorted start case=no
    appcleaner
    bbedit
    coreutils
    element-desktop
    gh
    ghostscript
    git
    hydra-check
    img2pdf
    ncdu
    nix-update
    nixpkgs-review
    openmw
    poppler-utils
    ripgrep
    syncthing-macos
    tailscale
    vim
    vlc-bin
    zapfast
    # keep-sorted end
  ];

  custom.fonts.enable = true;

  # Flakes, unfree, nixpkgs registry pin, weekly GC + store optimisation
  # (modules/darwin/nix-core.nix)
  custom.nix-core = {
    enable = true;
    # Compiling Intel Binaries
    extraPlatforms = [
      "x86_64-darwin"
      "aarch64-darwin"
    ];
    # Nix's default (one build per core, each using every core) can start
    # dozens of compilers at once and make the Mac unusable during big
    # builds. Queue builds instead; downloads from the binary cache aren't
    # affected.
    build = {
      maxJobs = 2;
      cores = 4;
    };
  };

  nix.settings.sandbox = "relaxed";

  # Reports this Mac's health to an Uptime Kuma push monitor on one of the
  # Oracle servers, which alerts if the reports stop or a background job it
  # is told to watch ended in an error (modules/darwin/heartbeat.nix). The
  # monitor's push URL is an agenix secret (secrets.nix).
  custom.heartbeat = {
    enable = true;
    urlFile = config.age.secrets."heartbeat-url".path;
  };

  # Reports this Mac's usage to Beszel's hub on Ginza
  # (modules/darwin/beszel-agent.nix)
  custom.beszel-agent = {
    enable = true;
    environmentFile = config.age.secrets."beszel-agent.env".path;
  };

  # nixkeeper's runs are started from Narita. Set this to true to do it
  # from here while that server is down (nixkeeper-start-runs.nix).
  custom.nixkeeper-start-runs.enable = false;

  # Compiling Linux Binaries
  nix.linux-builder.enable = false;

  system.primaryUser = "haoji";

  system.stateVersion = 6;

  system.configurationRevision = flake.rev or flake.dirtyRev or null;

  users.users.haoji.home = "/Users/haoji";

  nixpkgs.hostPlatform = "aarch64-darwin";

  # System zsh only sets up /etc/zshrc and the Nix environment; the
  # interactive config (oh-my-zsh, aliases, history) lives in home-manager
  # (modules/home-manager/zsh.nix, hosts/Kawagoe/users/haoji/zsh.nix)
  programs.zsh.enable = true;
}
