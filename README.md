# soloist-install

Installs or updates [Soloist](https://soloist-builds.spotifycdn.com) and its systemd service on a
64-bit Raspberry Pi OS.

## Usage

```
sudo ./install-soloist.sh <api_key> [service-name]
```

- `api_key` is required.
- `service-name` is optional. It defaults to the hostname with the first letter capitalised (`raspi` becomes `Raspi`).
- Re-run the same command to update the binary and restart the service.

The script installs the binary to `/usr/local/bin/soloist`, creates a `soloist` system user in the `audio` group,
keeps the name and key in `/etc/soloist/soloist.env` (root-only), and enables `soloist.service`.
The service uses the audio device `iec958:CARD=Device,DEV=0`.

## Checking it

```
systemctl status soloist
journalctl -u soloist -n 50
```
