#!/bin/bash
# =============================================================================
#  POST-INSTALL SCRIPT — Hyprland + yugg755i Dotfiles + Zen Browser
#  Dell OptiPlex 3060 MT | Intel UHD 630 (iGPU only)
#
#  Run this as your regular user AFTER first login from install-arch.sh
#
#  USAGE:
#    bash post-install.sh
# =============================================================================

set -e

echo ""
echo "=============================================="
echo "  Post-Install: Hyprland + Dotfiles Setup"
echo "  OptiPlex 3060 MT — Intel UHD 630"
echo "=============================================="
echo ""

# ── Step 0: Change password ───────────────────────────────────────────────────
echo "==> [0/12] Change your password now..."
passwd
echo ""

# ── Step 1: Full system update ────────────────────────────────────────────────
echo "==> [1/12] Updating system..."
sudo pacman -Syu --noconfirm
echo "    Done."

# ── Step 2: Intel iGPU drivers ────────────────────────────────────────────────
echo "==> [2/12] Installing Intel UHD 630 drivers..."
sudo pacman -S --noconfirm --needed \
  mesa \
  intel-media-driver \
  libva-intel-driver \
  vulkan-intel \
  lib32-mesa \
  lib32-vulkan-intel
echo "    Done."

# ── Step 3: Hyprland + Wayland stack ─────────────────────────────────────────
echo "==> [3/12] Installing Hyprland and Wayland stack..."
sudo pacman -S --noconfirm --needed \
  hyprland \
  xdg-desktop-portal-hyprland \
  xdg-desktop-portal-gtk \
  qt5-wayland \
  qt6-wayland \
  polkit-kde-agent
echo "    Done."

# ── Step 4: Audio (Pipewire) ──────────────────────────────────────────────────
echo "==> [4/12] Installing audio stack (Pipewire)..."
sudo pacman -S --noconfirm --needed \
  pipewire \
  pipewire-alsa \
  pipewire-pulse \
  pipewire-jack \
  wireplumber \
  pavucontrol
echo "    Done."

# ── Step 5: Dotfile app dependencies (pacman) ─────────────────────────────────
echo "==> [5/12] Installing dotfile dependencies..."
sudo pacman -S --noconfirm --needed \
  kitty \
  fish \
  waybar \
  swaync \
  swayosd \
  yazi \
  micro \
  fastfetch \
  btop \
  mpd \
  zathura \
  zathura-pdf-mupdf \
  rofi \
  stow \
  python \
  ttf-jetbrains-mono-nerd \
  noto-fonts \
  noto-fonts-emoji \
  noto-fonts-cjk \
  grim \
  slurp \
  wl-clipboard \
  brightnessctl \
  playerctl \
  network-manager-applet \
  bluez \
  bluez-utils \
  thunar \
  tumbler \
  unzip \
  p7zip \
  starship \
  wget \
  curl
echo "    Done."

# ── Step 6: Build paru (AUR helper) ──────────────────────────────────────────
echo "==> [6/12] Building paru AUR helper..."
if command -v paru &>/dev/null; then
  echo "    paru already installed, skipping."
else
  cd /tmp
  git clone https://aur.archlinux.org/paru.git
  cd paru
  makepkg -si --noconfirm
  cd ~
  rm -rf /tmp/paru
  echo "    Done."
fi

# ── Step 7: AUR packages ─────────────────────────────────────────────────────
echo "==> [7/12] Installing AUR packages (this may take a while)..."
paru -S --noconfirm --needed \
  matugen-bin \
  hyprpaper \
  hyprlock \
  hypridle \
  kvantum-qt5 \
  zen-browser-bin
echo "    Done."

# ── Step 8: Enable services ───────────────────────────────────────────────────
echo "==> [8/12] Enabling system services..."
sudo systemctl enable --now bluetooth
systemctl --user enable --now pipewire pipewire-pulse wireplumber 2>/dev/null || true
echo "    Done."

# ── Step 9: Clone and apply dotfiles ─────────────────────────────────────────
echo "==> [9/12] Cloning yugg755i dotfiles..."

if [ -d ~/dotfiles ]; then
  echo "    ~/dotfiles already exists, pulling latest..."
  cd ~/dotfiles && git pull
else
  git clone https://github.com/yugg755i/dotfiles.git ~/dotfiles
fi

echo "==> Backing up any existing configs..."
mkdir -p ~/.config-backup
for dir in hypr kitty fish waybar rofi swaync swayosd btop fastfetch matugen micro mpd rmpc yazi zathura gtk-3.0 gtk-4.0; do
  if [ -d ~/.config/$dir ]; then
    cp -r ~/.config/$dir ~/.config-backup/$dir
    echo "    backed up: ~/.config/$dir"
  fi
done

echo "==> Applying dotfiles with stow..."
cd ~/dotfiles
# stow each module individually to catch errors per-module
for dir in */; do
  module="${dir%/}"
  stow "$module" 2>/dev/null && echo "    stowed: $module" || echo "    WARN: conflict in $module — check manually"
done

# ── Step 10: Set Fish as default shell ────────────────────────────────────────
echo "==> [10/12] Setting Fish as default shell..."
chsh -s /usr/bin/fish
echo "    Done."

# ── Step 11: Directories and wallpaper ───────────────────────────────────────
echo "==> [11/12] Creating directories and downloading default wallpaper..."
mkdir -p ~/Pictures/wallpapers
mkdir -p ~/Pictures/screenshots
mkdir -p ~/Videos
mkdir -p ~/Documents

echo "    Downloading default wallpaper..."
wget -q -O ~/Pictures/wallpapers/default.jpg \
  "https://raw.githubusercontent.com/dusklinux/images/main/dark/0067.jpg" \
  && echo "    Wallpaper downloaded." \
  || echo "    WARN: Wallpaper download failed. Add one to ~/Pictures/wallpapers/ manually."

# ── Step 12: Hyprland autostart ───────────────────────────────────────────────
echo "==> [12/12] Configuring Hyprland autostart on TTY1..."

# bash profile (fallback)
if ! grep -q "exec Hyprland" ~/.bash_profile 2>/dev/null; then
  cat >> ~/.bash_profile <<'EOF'

# Auto-start Hyprland on TTY1
if [ -z "$DISPLAY" ] && [ "$XDG_VTNR" = "1" ]; then
  exec Hyprland
fi
EOF
fi

# fish login (primary since we set fish as shell)
mkdir -p ~/.config/fish
FISH_CONF=~/.config/fish/config.fish

# Only append if not already present (dotfiles may have config.fish already)
if ! grep -q "exec Hyprland" "$FISH_CONF" 2>/dev/null; then
  cat >> "$FISH_CONF" <<'EOF'

# Auto-start Hyprland on TTY1
if status is-login
  and test -z "$DISPLAY"
  and test "$XDG_VTNR" = "1"
  exec Hyprland
end
EOF
fi

# Set Zen Browser as default browser
xdg-settings set default-web-browser zen-browser.desktop 2>/dev/null || true

# ── Intel env vars in hyprland.conf ──────────────────────────────────────────
HYPR_CONF=~/.config/hypr/hyprland.conf
if [ -f "$HYPR_CONF" ]; then
  if ! grep -q "LIBVA_DRIVER_NAME" "$HYPR_CONF"; then
    # Prepend Intel env vars at the top of the existing hyprland.conf
    TMPFILE=$(mktemp)
    cat > "$TMPFILE" <<'EOF'
# ── Intel UHD 630 environment variables ───────────────────────────────────────
env = LIBVA_DRIVER_NAME,iHD
env = __GLX_VENDOR_LIBRARY_NAME,mesa
env = WLR_NO_HARDWARE_CURSORS,1

EOF
    cat "$HYPR_CONF" >> "$TMPFILE"
    mv "$TMPFILE" "$HYPR_CONF"
    echo "    Intel env vars injected into hyprland.conf"
  fi
fi

# ── Final summary ─────────────────────────────────────────────────────────────
echo ""
echo "=============================================="
echo "  POST-INSTALL COMPLETE"
echo ""
echo "  NEXT STEPS:"
echo ""
echo "  1. Reboot:        sudo reboot"
echo ""
echo "  2. Log in at TTY → Hyprland starts automatically"
echo ""
echo "  3. Generate dynamic colors from your wallpaper:"
echo "     matugen image ~/Pictures/wallpapers/default.jpg"
echo ""
echo "  4. KEY BINDINGS:"
echo "     Super + Enter  → Kitty terminal"
echo "     Super + R      → Rofi launcher"
echo "     Super + Q      → Close window"
echo "     Super + L      → Lock screen"
echo "     Super + 1-5    → Switch workspaces"
echo "     Print          → Screenshot (selection)"
echo ""
echo "  5. Change wallpaper anytime:"
echo "     matugen image /path/to/image.jpg"
echo "     (auto-recolors entire desktop)"
echo ""
echo "  6. Your old configs are backed up at:"
echo "     ~/.config-backup/"
echo ""
echo "  TROUBLESHOOTING:"
echo "  - Hyprland won't start:  cat ~/.cache/hyprland/hyprland.log"
echo "  - Audio issues:          systemctl --user status pipewire"
echo "  - Waybar missing icons:  confirm JetBrainsMono Nerd Font installed"
echo "=============================================="
