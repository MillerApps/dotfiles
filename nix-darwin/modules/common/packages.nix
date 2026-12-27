{pkgs, ...}: {
  nixpkgs = {
    # set our hostplatform
    hostPlatform = "aarch64-darwin";

    # Allow unfree packages
    config.allowUnfree = true;

    overlays = [
      (_: prev: let
        # Clang 23 rejects the pointer-to-pointer conversion in romkatv/libgit2.
        # Store the pointer by value. Allow nixpkgs to backport the same fix.
        fixLibgit2 = dep:
          if (dep.src.rev or null) == "tag-2ecf33948a4df9ef45a66c68b8ef24a5e60eaac6"
          then
            dep.overrideAttrs (old: {
              postPatch =
                (old.postPatch or "")
                + ''
                  substituteInPlace src/config_file.c \
                    --replace-warn '__atomic_store(&entry->payload, &entries,' \
                                   '__atomic_store_n(&entry->payload, entries,'
                '';
            })
          else dep;
      in {
        gitstatus = prev.gitstatus.overrideAttrs (old: {
          buildInputs = map fixLibgit2 old.buildInputs;
          passthru =
            old.passthru
            // {
              romkatv_libgit2 = fixLibgit2 old.passthru.romkatv_libgit2;
            };
        });
      })
    ];
  };

  # List packages installed in system profile. To search by name, run:
  # $ nix-env -qaP | grep wget
  environment.systemPackages = with pkgs; [
    neovim
    git
    lazygit
    lazydocker
    bat
    btop
    eza
    gh
    fzf
    glow
    yazi
    zoxide
    zsh-autosuggestions
    zsh-syntax-highlighting
    lua
    go
    serpl
    # Apparently this is not compatible with lix but worked until today
    # https://github.com/NixOS/nixpkgs/issues/358329
    # nixd
    nil
    alejandra
    ripgrep
    zsh-powerlevel10k
    oh-my-zsh
    just
    atuin
    tree-sitter
    vhs
    charm-freeze
  ];
}
