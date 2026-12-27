{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.custom.ghw;

  # Where 1Password's command-line tool works together with the app: it has
  # to be this copy, which programs._1password installs
  op = if pkgs.stdenv.hostPlatform.isDarwin then "/usr/local/bin/op" else "/run/wrappers/bin/op";

  ghw = pkgs.writeShellApplication {
    name = "ghw";
    text = ''
      # Its own line, so a refused approval stops here
      token=$(${op} item get ${lib.escapeShellArg cfg.item} --fields label=credential --reveal)
      GH_TOKEN=$token exec ${lib.getExe pkgs.gh} "$@"
    '';
  };
in
{
  # `ghw` is `gh` with a token that stays in 1Password, which asks before
  # handing it over for one command. It needs "Integrate with 1Password CLI"
  # switched on in the app (Settings, Developer).
  options.custom.ghw = {
    enable = lib.mkEnableOption "ghw, the GitHub CLI with a token that 1Password asks to approve";
    item = lib.mkOption {
      type = lib.types.str;
      default = "GitHub ghw token";
      description = "Name of the 1Password item, an API Credential, that holds the token.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ ghw ];
  };
}
