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
