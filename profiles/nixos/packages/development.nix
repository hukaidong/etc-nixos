{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    # Build tools
    gcc
    gnumake
    unzip
    rclone

    # Unstable's Nix 2.35 fork fails with libgit2 2.0. See upstream-checks/devenv.sh.
    devenv

    # Development utilities
    bat
    btop
    fd
    fzf
    htop
    jq
    just
    ripgrep
    tree

    rlwrap
    sqlite

    # Node package manager; used by `dsh plugin --profile <name> add ...`
    pnpm
  ];
}
