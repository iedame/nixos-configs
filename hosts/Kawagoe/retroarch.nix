{ lib, pkgs, ... }:

let
  # Without its own `retroarch-<core>` launcher, which would build the core
  # again with every RetroArch update
  noLauncher = core: core.overrideAttrs { includeRetroArch = false; };

  # The core asks for a macOS too old for the functions it uses: leave the
  # version to nixpkgs
  withoutOldMacOS =
    file: line: core:
    core.overrideAttrs {
      postPatch = ''
        substituteInPlace ${file} --replace-fail ${lib.escapeShellArg line} ""
      '';
    };
in
{
  # TEMPORARY (WA-19, docs/workarounds.md): a RetroArch that builds on macOS,
  # from pkgs/, and the fixes two of the cores need.
  nixpkgs.overlays = [
    (final: _prev: {
      retroarch-bare = final.callPackage ./pkgs/retroarch-bare/package.nix { };
    })
  ];

  # The same cores as on Aurora (hosts/Aurora/gaming.nix). More are added
  # here, not from RetroArch's online updater (nixpkgs turns that off).
  environment.systemPackages = [
    (pkgs.retroarch.withCores (
      cores:
      map noLauncher [
        # keep-sorted start case=no
        (withoutOldMacOS "CMakeLists.txt" ''set(CMAKE_OSX_DEPLOYMENT_TARGET "10.6")'' cores.mgba)
        (withoutOldMacOS "Makefile" "-mmacosx-version-min=10.1" cores.bsnes)
        cores.mesen
        # keep-sorted end
      ]
    ))
  ];
}
