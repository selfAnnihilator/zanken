# Close one program when memory runs out instead of letting the desktop freeze
sudo install -o root -g root -m 0644 "$ZANKEN_PATH/default/earlyoom/earlyoom" /etc/default/earlyoom
sudo systemctl enable earlyoom.service
