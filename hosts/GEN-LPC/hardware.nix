{
  config,
  lib,
  modulesPath,
  ...
}:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";

  boot.hibernation.devUUID = "1177be6d-1c50-4219-b757-3db3de0fdae1";
  boot.hibernation.resumeOffset = "9498624";
  boot.hibernation.swapSize = 8 * 2;

  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "ahci"
    "rtsx_pci_sdmmc"
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ "kvm-intel" ];
  boot.extraModulePackages = [ ];

  fileSystems."/" = {
    device = "/dev/disk/by-uuid/1177be6d-1c50-4219-b757-3db3de0fdae1";
    fsType = "ext4";
  };

  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
