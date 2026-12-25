{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.custom.claude-code;

  # TEMPORARY (WA-16 and WA-17, docs/workarounds.md): two of mcp-nixos's
  # dependencies fail their tests. Only its own Python packages change.
  mcp-nixos = pkgs.mcp-nixos.override {
    python3Packages = pkgs.python3Packages.overrideScope (
      _final: prev: {
        # WA-16: expects the client data without mcp's new `issuer` field
        fastmcp = prev.fastmcp.overridePythonAttrs (old: {
          disabledTests = old.disabledTests ++ [ "test_storage_data_structure" ];
        });
        # WA-17: some tests listen on localhost, which macOS's sandbox blocks,
        # and one expects a refused connection that macOS lets time out
        anthropic = prev.anthropic.overridePythonAttrs (old: {
          disabledTests = old.disabledTests ++ [ "test_aiohttp_refused_connection_is_not_a_timeout" ];
          __darwinAllowLocalNetworking = true;
        });
      }
    );
  };
in
{
  options.custom.claude-code = {
    enable = lib.mkEnableOption "Claude Code CLI with the nixos MCP server";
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
    };

    # Claude shells out to these for clipboard access on Linux (image paste
    # doesn't work without them); the nixpkgs wrapper doesn't include them
    home.packages = lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      pkgs.wl-clipboard
      pkgs.xclip
    ];
  };
}
