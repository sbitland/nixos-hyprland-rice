# Optional ly display manager configuration for NixOS.
#
# Import this file from your configuration.nix:
#
#   imports = [ ./rice/ly/nixos.nix ];
#
# The settings below use mkDefault, so anything you already define for
# services.displayManager.ly takes precedence.
{ lib, ... }:
{
  services.displayManager.ly = {
    enable = lib.mkDefault true;
    settings = {
      animation = lib.mkDefault "matrix";
      bigclock = lib.mkDefault true;
      clear_password = lib.mkDefault true;
      save = lib.mkDefault true;
    };
  };
}
