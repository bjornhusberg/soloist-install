#!/bin/bash
# Installs or updates Soloist and its systemd service on a 64-bit Raspberry Pi OS.
#
# Usage:  sudo ./install-soloist.sh [service-name]
# The script asks for the API key. Re-run it to update. The service name defaults to the hostname,
# capitalised (raspi -> Raspi).
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Run as root, e.g. sudo $0" >&2
  exit 1
fi

if [ ! -t 0 ]; then
  echo "Run this from an interactive terminal, so the API key can be typed in." >&2
  exit 1
fi
read -rsp "Soloist API key: " API_KEY
echo
if [ -z "$API_KEY" ]; then
  echo "No API key entered." >&2
  exit 1
fi

HOST_NAME=$(hostname)
SERVICE_NAME=${1:-${HOST_NAME^}}  # hostname with the first letter capitalised

AUDIO_DEVICE="iec958:CARD=Device,DEV=0"
DOWNLOAD_URL=https://soloist-builds.spotifycdn.com/soloist_release_arm64.tar.gz
BIN_PATH=/usr/local/bin/soloist
UNIT_PATH=/etc/systemd/system/soloist.service
ENV_DIR=/etc/soloist
ENV_FILE=$ENV_DIR/soloist.env
SERVICE_USER=soloist

case "$(uname -m)" in
  aarch64) ;;
  *) echo "Unsupported architecture: $(uname -m). This needs 64-bit Raspberry Pi OS (aarch64)." >&2; exit 1 ;;
esac

WORK_DIR=$(mktemp -d)
trap 'rm -rf "$WORK_DIR"' EXIT

echo "Downloading Soloist..."
curl -fL --retry 3 -o "$WORK_DIR/soloist.tar.gz" "$DOWNLOAD_URL"
tar -xzf "$WORK_DIR/soloist.tar.gz" -C "$WORK_DIR"

NEW_BIN="$WORK_DIR/soloist"
if [ ! -f "$NEW_BIN" ]; then
  echo "soloist binary not found in the root of the archive" >&2
  exit 1
fi

# Dedicated service user, in the audio group so it can open the sound card. Soloist keeps its data under
# the user's home, so the home is set to a directory the user owns (also fixes users created without one).
SERVICE_HOME=/var/lib/soloist
if ! id -u "$SERVICE_USER" >/dev/null 2>&1; then
  useradd --system --home-dir "$SERVICE_HOME" --shell /usr/sbin/nologin --groups audio "$SERVICE_USER"
else
  usermod -d "$SERVICE_HOME" "$SERVICE_USER"
fi
install -d -o "$SERVICE_USER" -g "$SERVICE_USER" -m 0750 "$SERVICE_HOME"

# Soloist needs a session bus and runtime directory for audio, as a logged-in user has. Lingering gives the
# service user a persistent session (/run/user/<uid>) without logging in.
loginctl enable-linger "$SERVICE_USER"
SERVICE_UID=$(id -u "$SERVICE_USER")

# Stop the running service before replacing the binary (fine if it isn't installed yet).
systemctl stop soloist.service 2>/dev/null || true

install -m 0755 "$NEW_BIN" "$BIN_PATH"

# Name and key go into a root-only environment file, read by the unit.
install -d -m 0755 "$ENV_DIR"
(umask 077; printf 'SOLOIST_NAME=%s\nSOLOIST_API_KEY=%s\n' "$SERVICE_NAME" "$API_KEY" > "$ENV_FILE")

cat > "$UNIT_PATH" <<EOF
[Unit]
Description=Soloist
After=network-online.target sound.target user@$SERVICE_UID.service
Wants=network-online.target user@$SERVICE_UID.service

[Service]
User=$SERVICE_USER
SupplementaryGroups=audio
Environment=XDG_RUNTIME_DIR=/run/user/$SERVICE_UID
Environment=DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$SERVICE_UID/bus
EnvironmentFile=$ENV_FILE
ExecStart=$BIN_PATH -n \${SOLOIST_NAME} -k \${SOLOIST_API_KEY} -d "$AUDIO_DEVICE"
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
chmod 0644 "$UNIT_PATH"

systemctl daemon-reload
systemctl enable soloist.service
systemctl restart soloist.service

echo "Soloist installed as '$SERVICE_NAME'."
systemctl --no-pager --full status soloist.service || true
