# This overlay, when applied to nixpkgs, adds the final neovim derivation to nixpkgs.
{inputs}: final: prev:
with final.pkgs.lib; let
  pkgs = final;

  # Use this to create a plugin from a flake input
  mkNvimPlugin = src: pname:
    pkgs.vimUtils.buildVimPlugin {
      inherit pname src;
      version = src.lastModifiedDate;
    };

  # Make sure we use the pinned nixpkgs instance for wrapNeovimUnstable,
  # otherwise it could have an incompatible signature when applying this overlay.
  pkgs-locked = inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system};

  # This is the helper function that builds the Neovim derivation.
  mkNeovim = pkgs.callPackage ./mkNeovim.nix {
      inherit (pkgs-locked) wrapNeovimUnstable neovimUtils;
    };

  # A plugin can either be a package or an attrset, such as
  # { plugin = <plugin>; # the package, e.g. pkgs.vimPlugins.blink-cmp
  #   config = <config>; # String; a config that will be loaded with the plugin
  #   # Boolean; Whether to automatically load the plugin as a 'start' plugin,
  #   # or as an 'opt' plugin, that can be loaded with `:packadd!`
  #   optional = <true|false>; # Default: false
  #   ...
  # }
  min-plugins = with pkgs.vimPlugins; [
    nvim-treesitter.withAllGrammars  # Highlighting for most languages | https://github.com/nvim-treesitter/nvim-treesitter

    # Completion, including LSP capabilities, snippets and command-line sources.
    # nixpkgs builds Blink's Rust matcher; no runtime binary downloads.
    blink-cmp

    # git integration plugins
    gitsigns-nvim # https://github.com/lewis6991/gitsigns.nvim/

    # UI
    lualine-nvim # Status line | https://github.com/nvim-lualine/lualine.nvim/
    statuscol-nvim # Status column | https://github.com/luukvbaal/statuscol.nvim/
    which-key-nvim  # Keybinding help popup | https://github.com/folke/which-key.nvim
    snacks-nvim # Pickers, indentation guides and vim.ui.select
    nvim-treesitter-context # nvim-treesitter-context

    # language support
    # Neovim provides gc/gcc commenting natively.
    nvim-ts-context-commentstring # https://github.com/joosepalviste/nvim-ts-context-commentstring/
    vim-sleuth  # Detect tabstop and shiftwidth | https://github.com/tpope/vim-sleuth

    # navigation/editing enhancement plugins
    oil-nvim  # Better file browser | https://github.com/stevearc/oil.nvim/
    (mkNvimPlugin inputs.oil-git "oil-git.nvim")
    vim-wordmotion  # Camel- and snake- case word motions | https://github.com/chaoren/vim-wordmotion/
    vim-indentwise  # Indent navigation for huge Python files | https://github.com/jeetsukumaran/vim-indentwise/
    vim-unimpaired # predefined ] and [ navigation keymaps | https://github.com/tpope/vim-unimpaired/
    nvim-surround # https://github.com/kylechui/nvim-surround/
    nvim-treesitter-textobjects # https://github.com/nvim-treesitter/nvim-treesitter-textobjects/

    # libraries that other plugins depend on
    nvim-web-devicons
    vim-repeat
  ];
  all-plugins = with pkgs.vimPlugins; min-plugins ++ [
    # plugins from nixpkgs go in here.
    # https://search.nixos.org/packages?channel=unstable&from=0&size=50&sort=relevance&type=packages&query=vimPlugins

    # Colorscheme
    nightfox-nvim  # https://github.com/EdenEast/nightfox.nvim

    # UI
    nvim-navic # Add LSP location to lualine | https://github.com/SmiteshP/nvim-navic

    # git integration plugins
    diffview-nvim
    (mkNvimPlugin inputs.remark "remark.nvim")

    # Useful utilities
    # nvim-unception  # Prevent nested neovim sessions | nvim-unception

    # bleeding-edge plugins from flake inputs
    # (mkNvimPlugin inputs.wf-nvim "wf.nvim") # (example) keymap hints | https://github.com/Cassin01/wf.nvim
  ];

  commonPackages = with pkgs; [
    git
    gh
    ripgrep
    fd
  ];

  extraPackages = with pkgs; commonPackages ++ [
    # language servers, etc.
    lua-language-server
    nil
    ruff  # Python
    clang-tools
    rust-analyzer
  ];
in {
  # This is the neovim derivation
  # returned by the overlay
  nvim-pkg = mkNeovim {
    plugins = all-plugins;
    inherit extraPackages;
  };

  # This is meant to be used within a devshell.
  # Instead of loading the lua Neovim configuration from
  # the Nix store, it is loaded from $XDG_CONFIG_HOME/nvim-dev
  nvim-dev = mkNeovim {
    plugins = all-plugins;
    inherit extraPackages;
    appName = "nvim-dev";
    wrapRc = false;
  };

  nvim-min = mkNeovim {
    plugins = min-plugins;
    extraPackages = commonPackages;
    ignoreConfigRegexes = [
      "^plugin/colorscheme.lua"
      "^plugin/diffview.lua"
      "^plugin/remark.lua"
    ];
  };

  # This can be symlinked in the devShell's shellHook
  nvim-luarc-json = final.mk-luarc-json {
    plugins = all-plugins;
  };

  # You can add as many derivations as you like.
  # Use `ignoreConfigRegexes` to filter out config
  # files you would not like to include.
  #
  # For example:
  #
  # nvim-pkg-no-lsp = mkNeovim {
  #   plugins = [];
  #   ignoreConfigRegexes = [
  #     "^ftplugin/.*.lua"
  #   ];
  #   inherit extraPackages;
  # };
}
