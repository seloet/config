#!/usr/bin/env bash
# Repartition the Crucial C400 256 GiB MLC SSD (currently mounted at /mnt/ssd-sdd1)
# into a 16 GiB Linux swap partition + ~222 GiB ext4 data/cache partition,
# and remove the old 16 GiB /swapfile_extra from the 5400 RPM root HDD.
set -euo pipefail

export PATH=/run/current-system/sw/bin:/run/wrappers/bin
[[ $EUID -eq 0 ]] || { echo 'Run this script with sudo.' >&2; exit 1; }

ssd_id=/dev/disk/by-id/ata-C400-MTFDDAK256MAM_000000001250035A30D0
ssd_device=$(readlink -f "$ssd_id")
swap_part="${ssd_device}1"
data_part="${ssd_device}2"

swap_uuid=7f3c9a2e-4b18-4d6f-9c12-8a5e3b0d4c11
data_uuid=4a8d6f12-9e3c-4b7a-8150-2d9f6c3e7b24
hdd_swap_uuid=1c4cc809-d9b9-4f70-92d3-b9405cf174e6
ssd_mount=/mnt/ssd-sdd1

[[ $(id -u sevi) == 1001 && $(id -g sevi) == 989 ]] || { echo 'User identity changed; refusing.' >&2; exit 1; }
[[ ! -L "$ssd_mount" ]] || { echo 'Mount path is a symlink; refusing.' >&2; exit 1; }

# Verify drive identity and confirm no critical mountpoints or unexpected files exist.
python3 - "$ssd_device" "$ssd_mount" <<'PY'
import json, os, subprocess, sys

dev, mnt = sys.argv[1], sys.argv[2]
d = json.loads(subprocess.check_output([
    'lsblk', '--tree', '-b', '-J',
    '-o', 'PATH,SIZE,MODEL,SERIAL,TRAN,RM,FSTYPE,MOUNTPOINTS',
    dev,
]))['blockdevices']
assert len(d) == 1, 'Unexpected disk topology; refusing'
u = d[0]
assert u['model'].strip() == 'C400-MTFDDAK256MAM' and u['serial'] == '000000001250035A30D0', \
    f"Drive identity mismatch: {u['model']} / {u['serial']}"
assert int(u['size']) == 256060514304 and u['tran'] == 'sata' and not u['rm'], \
    'Drive properties changed; refusing'

def check_mounts(node):
    for mp in (node.get('mountpoints') or []):
        if mp and mp != mnt:
            raise AssertionError(f'Unexpected mountpoint {mp} on target drive; refusing')
    for c in node.get('children', []):
        check_mounts(c)

check_mounts(u)

if os.path.ismount(mnt):
    entries = set(os.listdir(mnt))
    allowed = {'System Volume Information'}
    extra = entries - allowed
    assert not extra, f'{mnt} contains unexpected files {sorted(extra)}; refusing to erase'

print(f'Confirmed target: {dev} (C400-MTFDDAK256MAM, serial 000000001250035A30D0, 256 GB)', flush=True)
PY

# Stop automount unit and unmount /mnt/ssd-sdd1 cleanly before wiping.
systemctl stop 'mnt-ssd\x2dsdd1.automount' 'mnt-ssd\x2dsdd1.mount' 2>/dev/null || true
if mountpoint -q "$ssd_mount"; then
  umount "$ssd_mount"
fi

# Create GPT: 16 GiB Linux swap (part 1) + remaining ~222 GiB Linux ext4 (part 2).
printf 'label: gpt\nstart=2048, size=16G, type=S\ntype=L\n' | sfdisk --wipe always --wipe-partitions always "$ssd_device"
partprobe "$ssd_device" 2>/dev/null || true
udevadm settle

[[ -b "$swap_part" && -b "$data_part" ]] || { echo 'Expected partitions not found.' >&2; exit 1; }

mkswap -L SSD_SWAP -U "$swap_uuid" "$swap_part"
mkfs.ext4 -m 0 -L SSD_SDD1 -U "$data_uuid" "$data_part"
udevadm settle

[[ $(blkid -s UUID -o value "$swap_part") == "$swap_uuid" ]] || { echo 'Swap UUID verification failed.' >&2; exit 1; }
[[ $(blkid -s UUID -o value "$data_part") == "$data_uuid" ]] || { echo 'Data UUID verification failed.' >&2; exit 1; }

# Activate the new SSD swap first, then remove old HDD swapfile and HDD swap partition if active.
swapon -p 10 --discard=once "$swap_part"

if swapon --show=NAME --noheadings | grep -qx '/swapfile_extra'; then
  swapoff /swapfile_extra
fi
if [[ -f /swapfile_extra ]]; then
  rm -f /swapfile_extra
fi

if [[ -e "/dev/disk/by-uuid/$hdd_swap_uuid" ]]; then
  hdd_swap_dev=$(readlink -f "/dev/disk/by-uuid/$hdd_swap_uuid")
  if swapon --show=NAME --noheadings | grep -qx "$hdd_swap_dev"; then
    swapoff "$hdd_swap_dev"
  fi
fi

mkdir -p "$ssd_mount"
mount -t ext4 -o noatime "$data_part" "$ssd_mount"
chown 1001:989 "$ssd_mount"
chmod 0755 "$ssd_mount"
sync -f "$ssd_mount"

echo "=== Active Swap ==="
swapon --show
echo "=== Mounted /mnt/ssd-sdd1 ==="
findmnt --mountpoint "$ssd_mount"
df -h / "$ssd_mount"
echo "Done: Crucial C400 SSD now hosts 16 GiB swap + ~222 GiB ext4 at /mnt/ssd-sdd1, and /swapfile_extra was removed."
