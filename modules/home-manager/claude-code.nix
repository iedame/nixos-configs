{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.custom.claude-code;

  # mcp-nixos's own flake, built with our nixpkgs. It brings the FastMCP
  # version it needs, for itself only.
  # TEMPORARY (WA-18, docs/workarounds.md): some of its tests listen on
  # localhost, which macOS's sandbox blocks.
  mcp-nixos = (inputs.mcp-nixos.lib.mkMcpNixos { inherit pkgs; }).overridePythonAttrs {
    __darwinAllowLocalNetworking = true;
  };
in
{
  options.custom.claude-code = {
    enable = lib.mkEnableOption "Claude Code CLI with the nixos and nixkeeper MCP servers";
  };

  config = lib.mkIf cfg.enable {
    # The `claude` CLI. settings.json is deliberately not managed here, so
    # Claude (CLI and desktop app) can keep writing its own settings.
    programs.claude-code = {
      enable = true;

      # Package/option lookups for nixpkgs, NixOS, home-manager and
      # nix-darwin. Home-manager ships this as a generated plugin in
      # ~/.claude, so the tools are named mcp__plugin_hm_nixos__*.
      mcpServers.nixos = {
        type = "stdio";
        command = lib.getExe mcp-nixos;
      };

      # nixpkgs packages on nixkeeper.com: versions against upstream, Hydra
      # builds, update attempts, open PRs and issues, CVEs
      mcpServers.nixkeeper = {
        type = "stdio";
        command = lib.getExe inputs.nixkeeper-mcp.packages.${pkgs.stdenv.hostPlatform.system}.default;
      };
    };

    # Claude shells out to these for clipboard access on Linux (image paste
    # doesn't work without them); the nixpkgs wrapper doesn't include them
    home.packages = lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      pkgs.wl-clipboard
      pkgs.xclip
    ];
  };
}
