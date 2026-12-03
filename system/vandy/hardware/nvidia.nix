# hardware/nvidia.nix
{ config, ... }:

{
  hardware.graphics.enable = true;
  # ZenScreen MB16ACV fails DP Alt Mode here (no USB-PD contract on the port), so it
  # falls back to its DisplayLink chip; drive it over USB via DisplayLink/evdi.
  # Needs displaylink-630.zip in the Nix store first (see TROUBLESHOOT.md).
  # The displaylink driver entry also adds the evdi kernel module.
  services.xserver.videoDrivers = [
    "displaylink"
    "amdgpu"
    "nvidia"
  ];

  # GNOME on Wayland has no X driver hook to start DisplayLink Manager; start it at boot.
  systemd.services.dlm.wantedBy = [ "multi-user.target" ];

  # evdi kernel module, per https://wiki.nixos.org/wiki/Displaylink (kept here, not in
  # the generated hardware-configuration.nix, so nixos-generate-config can't drop it).
  boot.extraModulePackages = [ config.boot.kernelPackages.evdi ];
  boot.initrd.kernelModules = [ "evdi" ];

  # Mutter 51.0/51.1 + evdi 1.15.1: the DisplayLink screen stays black and gnome-shell
  # loops on "Page flip failed: drmModeAtomicCommit: Invalid argument" (mutter picks a
  # 10-bit AR30 buffer that evdi's planes reject; evdi#597, mutter#5100).
  # MUTTER_DEBUG_FORCE_KMS_MODE=simple does NOT fix it. Reported workaround for stock
  # evdi: disable mutter's FBO path. Remove once nixpkgs ships mutter >= 51.2.
  environment.sessionVariables.MUTTER_DEBUG_USE_FBOS = "0";

  hardware.nvidia = {
    open = true;

    modesetting.enable = true;
    nvidiaSettings = true;
    powerManagement.enable = true;

    powerManagement.finegrained = true;

    prime = {
      offload = {
        enable = true;
        enableOffloadCmd = true;
      };

      # sync.enable = true;

      amdgpuBusId = "PCI:101@0:0:0";
      nvidiaBusId = "PCI:1@0:0:0";
    };
  };
}
