{lib, ...}: {
  vars = {
    # Standalone home-manager has no NixOS user to take the uid from.
    user.uid = 1000;

  };
}
