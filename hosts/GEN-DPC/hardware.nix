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

  boot.hibernation.devUUID = "864978b2-784f-4528-8aa0-b1d2b84e1e12";
  boot.hibernation.resumeOffset = "77428736";
  boot.hibernation.swapSize = 16 * 2;

  boot = {
    initrd.availableKernelModules = [
      "nvme"
      "xhci_pci"
      "ahci"
      "usbhid"
    ];
    extraModulePackages = [ ];
    kernelModules = [
      "kvm-amd"
      "uinput"
    ];
    kernelParams = [
      "quiet"
      "loglevel=0"
      "splash"
      "amd_pstate=disable"
      "iommu.strict=0"
    ];

    kernel.sysctl = {
      # Heuristic overcommit. Strict mode (2) SIGBUS-crashes desktop apps
      # (Firefox, Node). See docs/adr/0003-heuristic-overcommit-on-desktops.md.
      "vm.overcommit_memory" = 0;
    };
  };

  fileSystems."/" = {
    device = "/dev/disk/by-uuid/864978b2-784f-4528-8aa0-b1d2b84e1e12";
    fsType = "ext4";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/B442-5062";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  hardware = {
    uinput.enable = true;
    cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
    # Viotek GFV22CB, the centre panel at the desk. Consumed by the greeter
    # (modules/greeter.nix) to pin its warm surface here instead of whichever
    # connector Hyprland's auto-placement would put at (0,0).
    primaryMonitor = "desc:Viewteck Co. Ltd. GFV22CB";
    # The modes the session runs these at (dotfiles-nix,
    # hosts/GEN-DPC/hyprland-outputs.nix), so the greeter's compositor leaves
    # every panel in the mode the session is about to ask for. The Viotek
    # and the Cintiq run above 60Hz in the session, which `preferred` is not
    # guaranteed to pick — a mismatch re-syncs the panel on every login.
    monitorModes = {
      "desc:I-O Data Device Inc EX-LDGCQ241D GH30106986BW" = "2560x1440@59.95";
      "desc:Wacom Tech Cintiq Pro 22 4DQ01C1000153" = "3840x2160@120";
      "desc:Viewteck Co. Ltd. GFV22CB" = "1920x1080@144.00";
    };
  };
}
