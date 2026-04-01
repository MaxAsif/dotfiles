# Libinput Gestures with sway for touchpad gestures

https://github.com/bulletmark/libinput-gestures

```
sudo gpasswd -a $USER input
newgrp input
sudo dnf install -y wmctrl xdotool

git clone https://github.com/bulletmark/libinput-gestures.git
cd libinput-gestures
sudo ./libinput-gestures-setup install

libinput-gestures-setup autostart start

cp libinput-gestures.conf ~/.config/
libinput-gestures &
```
