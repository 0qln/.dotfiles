{pkgs, ...}: {
  programs.nixvim = {
    extraPlugins = [
      (pkgs.vimUtils.buildVimPlugin {
        name = "crease-nvim";
        src = pkgs.fetchFromGitHub {
          owner = "MarcusSanchez";
          repo = "crease.nvim";
          rev = "d81ba02d0994416da083e1a561f78ffad368dc63";
          hash = "sha256-X+UAWwtT+oDh+j0J5kItXaew8ia80AeAdYIW7MpeZRg=";
        };
      })
    ];
    extraConfigLua = ''
      require("crease").setup()
    '';

    # Folds created on LSP attach or edits would otherwise start closed with
    # the default foldlevel=0.
    opts = {
      foldlevel = 99;
      foldlevelstart = 99;
      foldenable = true;
    };
  };
}
