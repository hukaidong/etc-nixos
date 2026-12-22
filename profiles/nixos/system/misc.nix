{ config, ... }:
{
  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      trusted-users = [ "kaidong" ];
      secret-key-files = [ "/etc/nix/digix-nix.key" ];

      # Prebuilt pkgs.ai-tools (numtide/llm-agents.nix) packages, so Rust
      # tools such as codex are fetched instead of compiled locally. Hits
      # only while that input keeps its own nixpkgs (no `follows`).
      extra-substituters = [ "https://cache.numtide.com" ];
      extra-trusted-public-keys = [
        "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      ];
    };

    extraOptions = ''
      !include ${config.sops.secrets."nix-access-tokens".path}
    '';
  };
}
