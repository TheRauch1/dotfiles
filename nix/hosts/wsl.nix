# WSL (Ubuntu), standalone home-manager:
#   home-manager switch --flake ~/dev/dotfiles#wsl
# Your own ~/.zshrc and ~/.bashrc stay; pi's endpoint stays yours
# (cockpit/pi-endpoint.sh); Claude Code keeps its own installer.
{
  home.username = "kajra";
  home.homeDirectory = "/home/kajra";
  home.stateVersion = "26.05";

  dotfiles.enable = true;
  dotfiles.shell = "rc-line";

  # home-manager itself, for `home-manager switch` after the first run.
  programs.home-manager.enable = true;
}
