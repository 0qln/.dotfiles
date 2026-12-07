{...}: {
  programs.nixvim = {
    plugins.nvim-ufo.enable = true;

    # ufo creates folds itself; with the default foldlevel=0 every fold it
    # (re)creates on LSP attach or edits starts closed.
    opts = {
      foldlevel = 99;
      foldlevelstart = 99;
      foldenable = true;
    };
  };
}
