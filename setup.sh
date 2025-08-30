#!/bin/bash
set -e

echo "=== Home Server Setup: Pi-hole, OctoPrint+OctoEverywhere, NAS, Minecraft ==="

# ---- Update & Essentials ----
echo "[1/8] Updating system..."
sudo apt update && sudo apt upgrade -y
sudo apt install -y git curl python3-pip python3-venv openjdk-17-jre-headless samba ufw screen

# ---- Pi-hole ----
echo "[2/8] Installing Pi-hole..."
curl -sSL https://install.pi-hole.net | bash

# ---- OctoPrint ----
echo "[3/8] Installing OctoPrint..."
useradd -m octoprint || true
cd /home/octoprint
sudo -u octoprint python3 -m venv venv
sudo -u octoprint ./venv/bin/pip install --upgrade pip
sudo -u octoprint ./venv/bin/pip install octoprint

# OctoPrint systemd service
cat >/etc/systemd/system/octoprint.service <<EOL
[Unit]
Description=OctoPrint
After=network.target

[Service]
Type=simple
User=octoprint
ExecStart=/home/octoprint/venv/bin/octoprint serve
Restart=always

[Install]
WantedBy=multi-user.target
EOL

systemctl daemon-reload
systemctl enable octoprint
systemctl start octoprint

# ---- OctoEverywhere Plugin ----
echo "[4/8] Installing OctoEverywhere plugin..."
sudo -u octoprint /home/octoprint/venv/bin/octoprint plugins install OctoEverywhere

# ---- Samba NAS ----
echo "[5/8] Configuring Samba NAS..."
sudo mkdir -p /srv/storage
sudo chown nobody:nogroup /srv/storage
sudo chmod 777 /srv/storage
cat >>/etc/samba/smb.conf <<EOL

[Storage]
path = /srv/storage
browseable = yes
writable = yes
guest ok = yes
create mask = 0775
EOL

sudo systemctl restart smbd

# ---- Minecraft Server ----
echo "[6/8] Setting up Minecraft server..."
useradd -m minecraft || true
cd /home/minecraft
sudo -u minecraft mkdir -p server && cd server
sudo -u minecraft wget https://launcher.mojang.com/v1/objects/e3e9d8b7f4e174b2fcf5e3d4a232f61a7d34f9b7/server.jar -O server.jar
echo "eula=true" > eula.txt

# Minecraft systemd service
cat >/etc/systemd/system/minecraft.service <<EOL
[Unit]
Description=Minecraft Server
After=network.target

[Service]
User=minecraft
WorkingDirectory=/home/minecraft/server
ExecStart=/usr/bin/java -Xmx6G -Xms1G -jar server.jar nogui
Restart=always

[Install]
WantedBy=multi-user.target
EOL

systemctl daemon-reload
systemctl enable minecraft
systemctl start minecraft

# ---- Firewall ----
echo "[7/8] Configuring firewall..."
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw allow 5000/tcp    # OctoPrint
ufw allow 25565/tcp   # Minecraft
ufw enable

# ---- Finish ----
echo "[8/8] Setup complete!"
echo "Pi-hole Admin: http://$(hostname -I | awk '{print $1}')/admin"
echo "OctoPrint: http://$(hostname -I | awk '{print $1}'):5000"
echo "Minecraft Server IP: $(hostname -I | awk '{print $1}'):25565"
echo "NAS Storage: \\\\$(hostname -I | awk '{print $1}')\\Storage"
