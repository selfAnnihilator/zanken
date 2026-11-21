echo "Use power-saver on battery and let hybrid-laptop NVIDIA GPUs power off when idle"

if [[ -d /usr/lib/zanken ]]; then
  sudo install -o root -g root -m 0755 \
    "$ZANKEN_PATH/bin/zanken-powerprofiles-set" \
    /usr/lib/zanken/zanken-powerprofiles-set
fi

if lspci | grep -qi 'nvidia' && zanken-hw-hybrid-gpu; then
  # Stop forcing apps onto the dGPU, which kept it awake
  niri_config="$HOME/.config/niri/config.kdl"
  if [[ -f $niri_config ]] && grep -q '^// Zanken NVIDIA environment$' "$niri_config"; then
    sed -i '/^\/\/ Zanken NVIDIA environment$/,/^\/\/ End Zanken NVIDIA environment$/d' "$niri_config"
  fi

  # Drop zanken's early-load modules; they hang boot if the dGPU is switched off
  if [[ -f /etc/mkinitcpio.conf.d/nvidia.conf ]] &&
    grep -qx 'MODULES+=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)' /etc/mkinitcpio.conf.d/nvidia.conf; then
    sudo rm -f /etc/mkinitcpio.conf.d/nvidia.conf
    if zanken-cmd-present limine-mkinitcpio; then
      sudo limine-mkinitcpio
    else
      sudo mkinitcpio -P
    fi
  fi

  source "$ZANKEN_PATH/install/config/hardware/nvidia-rtd3.sh"
fi
