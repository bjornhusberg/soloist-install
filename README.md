# soloist-install

Installs or updates [Soloist](https://soloist-builds.spotifycdn.com) and its systemd service on a
64-bit Raspberry Pi OS.

## Install or update

Run this on the Pi, in a terminal. It asks for your Soloist API key:

```
sudo bash -c "$(curl -fsSL https://raw.githubusercontent.com/bjornhusberg/soloist-install/main/install-soloist.sh)"
```

To use a different service name, pass it after the script's name, e.g. `... install-soloist.sh Kitchen`.
Run the same command again to update.

## What it does

- Installs the binary to `/usr/local/bin/soloist`.
- Creates a `soloist` system user in the `audio` group, with its home in `/var/lib/soloist`, and enables lingering so it gets a session bus.
- Keeps the name and key in `/etc/soloist/soloist.env` (root-only), and enables `soloist.service`.
- The service name defaults to the hostname with the first letter capitalised (`raspi` becomes `Raspi`).
- The service uses the audio device `iec958:CARD=Device,DEV=0`.

## Checking it

```
systemctl status soloist
journalctl -u soloist -n 50
```
