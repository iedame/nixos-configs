{ pkgs, ... }:
{
  custom.zsh = {
    enable = true;
    suggestionAliases = true;
    darwinAliases = true;
    extraAliases = {
      update = "nh darwin switch";
    };
  };

  programs.zsh.initContent = ''
    # Test a nixpkgs PR on GitHub Actions, in iedame's repositories:
    #   review-gha <pr> (or gha <pr>): nixpkgs-review, builds what it changes
    #   npb-gha <pr>: npb, compares the builds before and after it
    # What follows the number goes to "gh workflow run", such as
    # "-f post-result=false" to not comment on the PR.
    start-pr-workflow() {
      local name=$1 repo=$2 workflow=$3 pr=$4
      if [[ $pr != <-> ]]; then
        echo "Usage: $name <pr-number> [-f input=value ...]"
        return 1
      fi
      shift 4
      ${pkgs.gh}/bin/gh workflow run $workflow --repo $repo -f pr=$pr "$@" || return
      echo "Started for PR $pr: https://github.com/$repo/actions/workflows/$workflow"
    }
    review-gha() { start-pr-workflow review-gha iedame/nixpkgs-review-gha review.yml "$@" }
    npb-gha() { start-pr-workflow npb-gha iedame/npb-gha npb.yml "$@" }
    alias gha=review-gha
  '';
}
