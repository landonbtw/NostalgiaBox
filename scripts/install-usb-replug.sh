#!/usr/bin/env bash
#
# Make the cartoons USB drive remount itself when it is unplugged and plugged
# back in (new episodes added on another computer), then restart NostalgiaBox.
#
# Usage: ./scripts/install-usb-replug.sh [MOUNT_POINT]
#   MOUNT_POINT defaults to mixed.path from config.yaml. The drive must be
#   plugged in and listed in /etc/fstab (by UUID) at that mount point.
#
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPTS="${REPO_DIR}/scripts"

MP="${1:-}"
if [[ -z "${MP}" ]]; then
  MP="$(awk '/^mixed:/{m=1} m && /^[[:space:]]+path:/{print $2; exit}' "${REPO_DIR}/config.yaml")"
fi
MP="${MP%/}"
if [[ -z "${MP}" ]]; then
  echo "error: no mount point given and none found under mixed.path in config.yaml" >&2
  exit 1
fi

ls "${MP}" >/dev/null 2>&1 || true   # wake an automount
SRC="$(findmnt -n -o SOURCE -t vfat,exfat,ext4,ntfs,ntfs3 "${MP}" || true)"
if [[ -z "${SRC}" ]]; then
  echo "error: nothing is mounted at ${MP}; plug the drive in first" >&2
  exit 1
fi
UUID="$(blkid -s UUID -o value "${SRC}")"
MOUNT_UNIT="$(systemd-escape --path "${MP}")"
if ! grep -q "UUID=${UUID}" /etc/fstab; then
  echo "warning: UUID=${UUID} is not in /etc/fstab; add a line like" >&2
  echo "  UUID=${UUID} ${MP} vfat uid=1000,gid=1000,umask=022,utf8,nofail,x-systemd.automount,x-systemd.idle-timeout=60 0 0" >&2
fi

echo "==> Drive ${SRC} (UUID ${UUID}) at ${MP}"
render() {
  sed -e "s|__UUID__|${UUID}|g" -e "s|__MOUNT__|${MP}|g" -e "s|__MOUNT_UNIT__|${MOUNT_UNIT}|g" "$1"
}
render "${SCRIPTS}/usb-replug.sh" | sudo tee /usr/local/sbin/nostalgiabox-usb-replug.sh >/dev/null
sudo chmod 755 /usr/local/sbin/nostalgiabox-usb-replug.sh
sudo cp "${SCRIPTS}/nostalgiabox-usb-replug@.service" /etc/systemd/system/
render "${SCRIPTS}/90-nostalgiabox-usb-replug.rules" | sudo tee /etc/udev/rules.d/90-nostalgiabox-usb-replug.rules >/dev/null

sudo systemctl daemon-reload
sudo udevadm control --reload-rules

cat <<MSG

==> Installed. Unplug and replug the drive, then check:
  journalctl -t nostalgiabox-usb-replug
MSG
