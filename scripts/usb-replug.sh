#!/bin/sh
# Remount the cartoons USB drive when it is unplugged and plugged back in.
# Rendered and installed by install-usb-replug.sh; run by
# nostalgiabox-usb-replug@{add,remove}.service from a udev rule.
#
# Without this, a replugged drive often comes back under a new name
# (sda1 -> sdb1) while the old, dead mount stays in place (the player
# still held files on it), so every channel goes empty until a reboot.
UUID="__UUID__"
MP="__MOUNT__"
MOUNT_UNIT="__MOUNT_UNIT__"
log() { logger -t nostalgiabox-usb-replug "$*"; }

case "$1" in
  remove)
    log "drive removed: lazy-unmounting $MP"
    umount -l "$MP" 2>/dev/null
    systemctl stop "$MOUNT_UNIT.mount" 2>/dev/null
    systemctl reset-failed "$MOUNT_UNIT.mount" 2>/dev/null
    ;;
  add)
    sleep 2
    DEV=$(blkid -U "$UUID")
    SRC=$(findmnt -n -o SOURCE -t vfat,exfat,ext4,ntfs,ntfs3 "$MP")
    if [ -n "$SRC" ] && [ "$SRC" != "$DEV" ]; then
      log "stale mount $SRC (drive is now $DEV): unmounting"
      umount -l "$MP"
    fi
    if systemctl list-unit-files "$MOUNT_UNIT.automount" >/dev/null 2>&1; then
      systemctl restart "$MOUNT_UNIT.automount"
    else
      systemctl restart "$MOUNT_UNIT.mount"
    fi
    ls "$MP" >/dev/null 2>&1
    log "drive added ($DEV), mounted from $(findmnt -n -o SOURCE -t vfat,exfat,ext4,ntfs,ntfs3 "$MP"): restarting nostalgiabox"
    systemctl restart nostalgiabox.service
    ;;
  *)
    echo "usage: $0 add|remove" >&2
    exit 2
    ;;
esac
