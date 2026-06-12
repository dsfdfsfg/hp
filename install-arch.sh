#!/bin/bash
# =============================================================================
#  ARCH LINUX BASE INSTALLER — Dell OptiPlex 3060 MT (iGPU only)
#  Run from Arch Live ISO as root
#
#  BEFORE RUNNING:
#    1. Run 'lsblk' and confirm /dev/sda is your 120GB SATA SSD
#    2. Make sure you booted in UEFI mode (not Legacy/CSM)
#    3. Have internet (ethernet recommended)
#
#  USAGE:
#    bash install-arch.sh
#
#  After completion:
#    umount -R /mnt && reboot
#    Then run post-install.sh as your user
# =============================================================================

set -e

# ── Configuration ─────────────────────────────────────────────────────────────
DISK="/dev/sda"          # Change if your SATA SSD is different (check with lsblk)
USERNAME="shreshth"      # Your username
HOSTNAME="optiplex"      # Machine hostname
TIMEZONE="Asia/Kolkata"
LOCALE="en_IN.UTF-8"
TEMP_PASSWORD="changeme" # You will be prompted to change this on first login
# ─────────────────────────────────────────────────────────────────────────────

echo ""
echo "=============================================="
echo "  Arch Linux Installer — OptiPlex 3060 MT"
echo "=============================================="
echo ""
echo "  Disk    : $DISK"
echo "  User    : $USERNAME"
echo "  Host    : $HOSTNAME"
echo "  Timezone: $TIMEZONE"
echo ""
echo "  WARNING: This will WIPE $DISK completely."
echo "  Press Ctrl+C within 10 seconds to cancel."
echo ""
sleep 10

# ── Pre-flight checks ─────────────────────────────────────────────────────────
echo "==> Checking UEFI mode..."
if [ ! -d /sys/firmware/efi/efivars ]; then
  echo "ERROR: Not booted in UEFI mode. Enable UEFI in BIOS and retry."
  exit 1
fi
echo "    OK — UEFI confirmed."

echo "==> Checking internet..."
if ! ping -c 1 archlinux.org &>/dev/null; then
  echo "ERROR: No internet. Connect via ethernet or run 'iwctl' for WiFi."
  exit 1
fi
echo "    OK — internet confirmed."

echo "==> Confirming disk $DISK exists..."
if [ ! -b "$DISK" ]; then
  echo "ERROR: $DISK not found. Run 'lsblk' and update DISK= in this script."
  exit 1
fi
echo "    OK — disk found."

# ── Time sync ─────────────────────────────────────────────────────────────────
echo "==> Syncing system clock..."
timedatectl set-ntp true
sleep 2

# ── Partitioning ──────────────────────────────────────────────────────────────
echo "==> Partitioning $DISK..."
parted -s "$DISK" mklabel gpt
parted -s "$DISK" mkpart ESP fat32 1MiB 513MiB
parted -s "$DISK" set 1 esp on
parted -s "$DISK" mkpart swap linux-swap 513MiB 8.5GiB
parted -s "$DISK" mkpart root ext4 8.5GiB 100%
echo "    Done."

# ── Formatting ────────────────────────────────────────────────────────────────
echo "==> Formatting partitions..."
mkfs.fat -F32 "${DISK}1"
mkswap "${DISK}2"
mkfs.ext4 -F "${DISK}3"
echo "    Done."

# ── Mounting ──────────────────────────────────────────────────────────────────
echo "==> Mounting..."
mount "${DISK}3" /mnt
mkdir -p /mnt/boot/efi
mount "${DISK}1" /mnt/boot/efi
swapon "${DISK}2"
echo "    Done."

# ── Pacstrap ──────────────────────────────────────────────────────────────────
echo "==> Installing base system (this takes a few minutes)..."
pacstrap -K /mnt \
  base base-devel linux linux-firmware linux-headers \
  intel-ucode \
  networkmanager \
  grub efibootmgr \
  git nano sudo

# ── fstab ─────────────────────────────────────────────────────────────────────
echo "==> Generating fstab..."
genfstab -U /mnt >> /mnt/etc/fstab
echo "    fstab written."

# ── Chroot configuration ──────────────────────────────────────────────────────
echo "==> Configuring system inside chroot..."
arch-chroot /mnt /bin/bash <<CHROOT
set -e

echo "  -> Timezone..."
ln -sf /usr/share/zoneinfo/$TIMEZONE /etc/localtime
hwclock --systohc

echo "  -> Locale..."
echo "$LOCALE UTF-8" >> /etc/locale.gen
echo "en_US.UTF-8 UTF-8" >> /etc/locale.gen
locale-gen
echo "LANG=$LOCALE" > /etc/locale.conf

echo "  -> Hostname..."
echo "$HOSTNAME" > /etc/hostname
cat >> /etc/hosts <<EOF
127.0.0.1   localhost
::1         localhost
127.0.1.1   $HOSTNAME.localdomain $HOSTNAME
EOF

echo "  -> Root password (set to '$TEMP_PASSWORD')..."
echo "root:$TEMP_PASSWORD" | chpasswd

echo "  -> Creating user '$USERNAME'..."
useradd -m -G wheel,audio,video,storage,optical -s /bin/bash $USERNAME
echo "$USERNAME:$TEMP_PASSWORD" | chpasswd

echo "  -> Enabling sudo for wheel group..."
sed -i 's/^# %wheel ALL=(ALL:ALL) ALL/%wheel ALL=(ALL:ALL) ALL/' /etc/sudoers

echo "  -> Installing GRUB bootloader..."
grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=ARCH
grub-mkconfig -o /boot/grub/grub.cfg

echo "  -> Enabling NetworkManager..."
systemctl enable NetworkManager

echo "  -> Chroot configuration complete."
CHROOT

# ── Done ──────────────────────────────────────────────────────────────────────
echo ""
echo "=============================================="
echo "  BASE INSTALL COMPLETE"
echo ""
echo "  Both root and '$USERNAME' passwords are"
echo "  set to '$TEMP_PASSWORD'"
echo "  Change them on first login with: passwd"
echo ""
echo "  Next steps:"
echo "  1. umount -R /mnt && reboot"
echo "  2. Remove the USB drive when rebooting"
echo "  3. Log in as '$USERNAME'"
echo "  4. Run post-install.sh"
echo "=============================================="
