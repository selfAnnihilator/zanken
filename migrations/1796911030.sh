echo "Install earlyoom so running out of memory closes one program instead of freezing the desktop"

zanken-pkg-add earlyoom
sudo install -o root -g root -m 0644 "$ZANKEN_PATH/default/earlyoom/earlyoom" /etc/default/earlyoom
sudo systemctl enable --now earlyoom.service
sudo systemctl restart earlyoom.service
