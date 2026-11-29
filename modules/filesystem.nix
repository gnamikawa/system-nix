{ pkgs, ... }:
{
  boot.supportedFilesystems = {
    "ntfs" = true;
    "vfat" = true;
    "exfat" = true;
  };
  environment.systemPackages = with pkgs; [
    ntfs3g # NTFS read/write support
    exfatprogs # exFAT support
    dosfstools # FAT/FAT32 tools (fsck, mkfs)
  ];

  services.gvfs.enable = true; # Unified interface method to access an assorted set of independent protocols using URIs. Somewhat similar to the concept of fuse mounts but with URIs.
  services.tumbler.enable = true; # Thumbnailer

  services.udisks2 = {
    enable = true;
    mountOnMedia = true;
  };

  # Internal drives need admin authentication to mount by default, so the
  # login-time automount (udiskie, in dotfiles-nix) would stop at a password
  # prompt. Like Ubuntu's desktop policy, let an admin at the seat mount them.
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (action.id == "org.freedesktop.udisks2.filesystem-mount-system" &&
          subject.local && subject.active && subject.isInGroup("wheel")) {
        return polkit.Result.YES;
      }
    });
  '';

  programs.thunar = {
    enable = true;
    plugins = with pkgs; [
      thunar-archive-plugin
      thunar-volman
    ];
  };

  users.users.genzo.extraGroups = [
    "storage"
  ];
}
