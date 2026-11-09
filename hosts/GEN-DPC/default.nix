{ ... }:
{
  imports = [
    ./hardware.nix
    ./nvidia.nix
    ./wacom.nix
    ./steam.nix
    ./ollama.nix
    ./gpu-unlock.nix
  ];

  networking.hostName = "GEN-DPC";

  # A desktop never leaves its network, so while disconnected it scans for it
  # every second, forever. iwd is the Wi-Fi engine because it is the one with
  # a scan-interval setting: NetworkManager's own schedule with wpa_supplicant
  # is fixed in its source at 3 seconds growing to 120. iwd doubles the
  # interval from the first value up to the second, so equal values mean no
  # slowing down. The values are whole seconds; iwd rejects fractions. iwd also
  # does the connecting, and NetworkManager's autoconnect-retries settings are
  # ignored under it.
  #
  # Blacklisting is off. After a failed connect iwd avoids that access point
  # for 60 seconds by default, so one failure on each of the hotspot's
  # addresses left nothing to try for over a minute even though every scan
  # found the network (2026-11-10 log). Off, iwd retries on its next scan.
  networking.networkmanager.wifi.backend = "iwd";
  networking.wireless.iwd.settings = {
    Scan = {
      InitialPeriodicScanInterval = 1;
      MaximumPeriodicScanInterval = 1;
    };
    Blacklist.InitialTimeout = 0;
  };

  boot.loader.grub.device = "nodev";
  boot.loader.grub.efiSupport = true;
  # gpu-unlock.nix puts NVIDIA's GSP firmware in the initrd (~118 MB each), and
  # GRUB copies one per kept generation into the 1.9 GB /boot.
  boot.loader.grub.configurationLimit = 10;
  boot.loader.efi.canTouchEfiVariables = true;
}
