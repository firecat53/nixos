{
  # Grub Configuration without plymouth
  boot = {
    loader = {
      grub = {
        enable = true;
        configurationLimit = 10;
      };
    };
  };
}
