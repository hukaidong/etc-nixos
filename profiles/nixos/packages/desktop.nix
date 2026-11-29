{ pkgs, ... }:
{
  # Polonium is disabled due to minimal support over x11 backend
  environment.systemPackages = with pkgs; [
    # polonium
    telegram-desktop
    obs-studio
    # Without yt-dlp, which drags in deno and its from-source V8 build
    (mpv.override { youtubeSupport = false; })
    maim
    flameshot

    # I might not need those cli now but might regret later
    # so they are just commented and might be removed later
    # Fast developing application using unstable packages
    # unstable.antigravity-fhs

    # Daily updated nix ai tool sets
    # ai-tools.codex
    ai-tools.opencode
    ai-tools.claude-code
    ai-tools.claude-desktop
    ai-tools.dsh

    # required by opencode
    bun

    # paper document scanning
    xsane
    unpaper
    imagemagick
    ocrmypdf
    ghostscript
    poppler-utils
  ];
}
