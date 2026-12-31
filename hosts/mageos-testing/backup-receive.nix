{ config, pkgs, ... }:

# Receives vmbox-3's off-site ZFS backups (its /persist), as vmbox-1 did
# before this machine took it over and vmbox-2 has done since. vmbox-3 runs
# syncoid as the unprivileged `backupper` user into backup/vmbox-3, and
# zfs allow lets that user receive, snapshot and prune under backup/ only.
#
# The pool lives in a file on /srv, like the preview pool (./preview.nix),
# but on its own: preview's pool runs with sync=disabled, which a backup
# must not. Received datasets stay unmounted (canmount=off, mountpoint=none),
# so nothing a backup carries can appear in this machine's file tree.
#
# Restore: `zfs send -R backup/vmbox-3@<snap> | ssh vmbox-3 zfs recv ...`,
# or `zfs set mountpoint=/mnt/x canmount=on` on one dataset to read files.
let
  state = "/srv/backup";
in
{
  users.users.backupper = {
    isNormalUser = true;
    openssh.authorizedKeys.keys = [
      ''restrict,from="65.108.97.103,2a01:4f9:6b:28d6::1" ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILmTz/eTBExnFVL7exj5R3nqEMnUzHJyy7KTZsXiu/Hr vmbox-3-backupper''
    ];
  };

  # syncoid looks for these on the receiving side and compresses and buffers
  # the stream when it finds them.
  environment.systemPackages = [ pkgs.lzop pkgs.mbuffer pkgs.pv ];

  systemd.tmpfiles.rules = [ "d ${state} 0700 root root -" ];

  # Create the pool on first boot, import it on later ones (a file vdev is
  # not found by the normal import scan, hence -d), then grant backupper its
  # rights; zfs allow is idempotent.
  systemd.services.backup-pool = {
    description = "ZFS pool for received backups";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-tmpfiles-setup.service" "systemd-modules-load.service" "users.target" ];
    unitConfig.RequiresMountsFor = "/srv";
    path = [ config.boot.zfs.package pkgs.coreutils pkgs.kmod ];
    serviceConfig = { Type = "oneshot"; RemainAfterExit = true; };
    script = ''
      modprobe zfs 2>/dev/null || modprobe -d /run/current-system/kernel-modules zfs
      if ! zpool list backup >/dev/null 2>&1; then
        if [ -e ${state}/pool.img ]; then
          zpool import -d ${state} backup
        else
          truncate -s 100G ${state}/pool.img
          zpool create -o ashift=12 -O compression=lz4 -O atime=off \
            -O mountpoint=none -O canmount=off backup ${state}/pool.img
        fi
      fi
      zfs allow -u backupper create,destroy,mount,receive,snapshot,canmount,mountpoint,userprop backup
    '';
  };

  # Scrub the backup pool regularly: a backup is only as good as its blocks.
  services.zfs.autoScrub = {
    enable = true;
    pools = [ "backup" ];
  };
}
