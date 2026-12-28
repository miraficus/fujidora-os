# Test ReGreet cursor and Steam Game Mode in the existing VM

These changes need a real login test. Save work and exit Steam before logging out of Plasma. The commands below use the existing `ja` account and QEMU SSH forwarding on host port 2222.

## On the host PC

Update the checkout and copy only the session files to the VM:

```bash
cd ~/GITHUB/fujidora-os
git fetch origin
git merge --ff-only origin/main
ssh -p 2222 ja@127.0.0.1 'mkdir -p ~/fujidora-session-update'
scp -P 2222 \
  root/usr/local/bin/fujidora-greeter \
  root/usr/local/bin/fujidora-steam-session \
  root/usr/share/wayland-sessions/fujidora-steam.desktop \
  root/etc/greetd/config.toml \
  ja@127.0.0.1:fujidora-session-update/
ssh -p 2222 ja@127.0.0.1
```

## Inside the installed VM

Install the launchers and session entry, and keep a backup of the current greetd configuration:

```bash
sudo install -m 755 ~/fujidora-session-update/fujidora-greeter ~/fujidora-session-update/fujidora-steam-session /usr/local/bin/
sudo install -D -m 644 ~/fujidora-session-update/fujidora-steam.desktop /usr/share/wayland-sessions/fujidora-steam.desktop
sudo cp -a /etc/greetd/config.toml /etc/greetd/config.toml.before-session-test
sudo install -m 644 ~/fujidora-session-update/config.toml /etc/greetd/config.toml
sudo restorecon /usr/local/bin/fujidora-greeter /usr/local/bin/fujidora-steam-session /usr/share/wayland-sessions/fujidora-steam.desktop /etc/greetd/config.toml
```

Now save work, exit Steam and log out of Plasma. Check whether ReGreet's cursor orientation and click position are correct. Select **Steam Game Mode** from its session menu and log in. The session is standalone Gamescope with Steam Big Picture; it is not the complete SteamOS service stack. In this VM keep the tested QEMU configuration with Vulkan Venus and HDA audio.

If the game session returns to the greeter, inspect through SSH:

```bash
cat ~/.local/state/fujidora/steam-session.log
sudo journalctl -b -u greetd --no-pager -n 60
```

If the greeter itself cannot start, restore the previous configuration through SSH. Restarting greetd ends any graphical session still using it:

```bash
sudo cp -a /etc/greetd/config.toml.before-session-test /etc/greetd/config.toml
sudo restorecon /etc/greetd/config.toml
sudo systemctl restart greetd
```

If the cursor is still wrong, report whether only the arrow is rotated or whether its movement/click position is also incorrect. Test an absolute USB tablet (`-device qemu-xhci -device usb-tablet`) as a separate QEMU input change rather than combining multiple new cursor settings at once.
