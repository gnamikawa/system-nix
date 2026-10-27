# Unlocks the full FP16/BF16 tensor issue rate on the RTX 3070 (GA104), as
# Zagitta/gpu-unlock describes it. The gpu_unlock kernel module runs from the
# initrd, before nvidia binds the card: nvidia is not in this host's initrd, so
# loading gpu_unlock there is enough to put it first. Upstream ships no Nix
# packaging, so the module and its firmware are built here from the pinned
# source.
#
# Suspend to RAM is covered: the module re-unlocks the card from its suspend
# notifier, ahead of nvidia's (powerManagement in nvidia.nix uses kernel
# suspend notifiers). Upstream does not cover hibernation, and resuming
# from hibernation has not been tested here.
{
  config,
  pkgs,
  gpuUnlockSrc,
  ...
}:
let
  kernel = config.boot.kernelPackages.kernel;

  # The firmware is extracted from this exact driver release; the module
  # requests it under gpu-unlock/<version>/. The hashes are upstream's, from
  # packaging/arch/PKGBUILD.
  nvidiaVersion = "610.43.03";
  nvidiaSource = pkgs.fetchurl {
    url = "https://download.nvidia.com/XFree86/NVIDIA-kernel-module-source/NVIDIA-kernel-module-source-${nvidiaVersion}.tar.xz";
    sha256 = "7e118923c7a23edc36114d63273a46e3e04e9af98695a42203e7ac2dfe9fc1dc";
  };
  nvidiaInstaller = pkgs.fetchurl {
    url = "https://download.nvidia.com/XFree86/Linux-x86_64/${nvidiaVersion}/NVIDIA-Linux-x86_64-${nvidiaVersion}-no-compat32.run";
    sha256 = "e084451db730a6df29d3d74f655749c4d236e3c945f7d94b5205e84318fe2f90";
  };

  firmwareScript = ''
    mkdir nvidia-source
    tar -xf ${nvidiaSource} -C nvidia-source
    python3 ${gpuUnlockSrc}/firmware/extract_gsp.py ${nvidiaInstaller} assets
    python3 ${gpuUnlockSrc}/firmware/extract_boot_assets.py \
      nvidia-source/NVIDIA-kernel-module-source-${nvidiaVersion} assets
    install -Dm444 -t $out/lib/firmware/gpu-unlock/${nvidiaVersion} assets/*.bin
  '';
  gpuUnlockFirmware = pkgs.runCommand "gpu-unlock-firmware-${nvidiaVersion}" {
    nativeBuildInputs = [
      pkgs.python3
      pkgs.zstd
    ];
  } firmwareScript;

  gpuUnlockModule = pkgs.stdenv.mkDerivation {
    pname = "gpu-unlock";
    version = "1.1.0-${kernel.version}";
    src = gpuUnlockSrc;
    sourceRoot = "source/kernel/gpu_unlock";
    nativeBuildInputs = kernel.moduleBuildDependencies;
    makeFlags = config.boot.kernelPackages.kernelModuleMakeFlags ++ [
      "KDIR=${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
    ];
    installPhase = ''
      install -Dm444 -t $out/lib/modules/${kernel.modDirVersion}/extra gpu_unlock.ko
    '';
  };
in
{
  boot.extraModulePackages = [ gpuUnlockModule ];
  # The initrd copies the firmware the module declares (MODULE_FIRMWARE)
  # from hardware.firmware.
  hardware.firmware = [ gpuUnlockFirmware ];
  boot.initrd.kernelModules = [ "gpu_unlock" ];
  # The module does nothing without this opt-in. Naming the card's PCI
  # address, rather than `all`, means a moved card is left alone instead
  # of being unlocked in an unexpected slot.
  boot.kernelParams = [ "gpu_unlock.targets=0000:08:00.0" ];
}
