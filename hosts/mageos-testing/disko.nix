# vmbox-1: two 477G NVMe drives, addressed by-id — nvme enumeration is
# not stable across boots on this box. System on the disk the BIOS boots
# (serial …137; hybrid BIOS + UEFI GRUB, ext4 per
# repo convention); the second is the state disk for the testing pipeline
# (worktree, sandboxes, bougie home, reports) mounted at /srv.
{
  disko.devices.disk = {
    main = {
      type = "disk";
      device = "/dev/disk/by-id/nvme-SAMSUNG_MZVL2512HCJQ-00B00_S675NX0T345137";
      content = {
        type = "gpt";
        partitions = {
          boot = {
            size = "1M";
            type = "EF02";
          };
          # Added in place on 2026-12-20 (root shrunk by 1 GiB from the rescue
          # system), so on this box it is p3 at the end of the disk; a fresh
          # install puts it before root. Mounts go by partlabel, so either works.
          ESP = {
            size = "1G";
            type = "EF00";
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
              mountOptions = [ "umask=0077" ];
            };
          };
          root = {
            size = "100%";
            content = {
              type = "filesystem";
              format = "ext4";
              mountpoint = "/";
              extraArgs = [ "-F" ];
            };
          };
        };
      };
    };
    state = {
      type = "disk";
      device = "/dev/disk/by-id/nvme-SAMSUNG_MZVL2512HCJQ-00B00_S675NX0T345147";
      content = {
        type = "gpt";
        partitions.srv = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/srv";
            mountOptions = [ "defaults" "nofail" "x-systemd.device-timeout=10s" ];
            extraArgs = [ "-F" ];
          };
        };
      };
    };
  };
}
