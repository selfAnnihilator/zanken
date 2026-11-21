# Hybrid laptops: let the NVIDIA GPU power itself off when unused (RTD3) and
# keep suspend working with preserved video memory. Sourced by nvidia.sh and
# by migrations; safe to run more than once.

sudo tee /etc/modprobe.d/nvidia-pm.conf <<EOF >/dev/null
options nvidia NVreg_DynamicPowerManagement=0x02
EOF

sudo install -m 0644 "$ZANKEN_PATH/default/udev/nvidia-rtd3.rules" /etc/udev/rules.d/80-nvidia-rtd3.rules
sudo udevadm control --reload 2>/dev/null

# Without these, suspend fails when NVreg_PreserveVideoMemoryAllocations=1
for unit in nvidia-suspend nvidia-resume nvidia-hibernate; do
  if systemctl list-unit-files "$unit.service" &>/dev/null; then
    sudo systemctl enable "$unit.service" 2>/dev/null
  fi
done

# Dynamic Boost (nvidia-powerd) only on AC
if systemctl list-unit-files nvidia-powerd.service &>/dev/null; then
  sudo install -D -m 0644 \
    "$ZANKEN_PATH/default/systemd/system/nvidia-powerd.service.d/zanken-ac-only.conf" \
    /etc/systemd/system/nvidia-powerd.service.d/zanken-ac-only.conf
  sudo install -D -m 0755 "$ZANKEN_PATH/bin/zanken-nvidia-powerd-ac" /usr/lib/zanken/zanken-nvidia-powerd-ac
  sudo install -m 0644 "$ZANKEN_PATH/default/systemd/system/zanken-nvidia-powerd-ac.service" \
    /etc/systemd/system/zanken-nvidia-powerd-ac.service
  sudo systemctl daemon-reload
  sudo systemctl enable --now zanken-nvidia-powerd-ac.service
fi
