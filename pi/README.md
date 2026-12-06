# Running this fork on the Raspberry Pi

Branch `pi` starts from the v2.8.0 release. Make your changes here, then deploy them:

```bash
./pi/deploy.sh      # from Git Bash, in the repo root
```

The deploy script works like this:

1. It builds the frontend on this PC.
2. It uploads the working tree to the Pi, including uncommitted edits, so you can try a change before committing it.
3. It compiles the backend on the Pi.
4. It installs the binary to `/opt/vikunja/vikunja`, restarts the service, and waits until the API answers.

The first compile takes a long time. Later builds reuse the Go build cache.

| What | Where (on the Pi) |
|---|---|
| App | http://192.168.86.23:3456/ (or the Pi's Tailscale IP, 100.95.101.0) |
| Config | `/etc/vikunja/config.yml` (it's created once and never overwritten) |
| Database + uploads | `/var/lib/vikunja/` (SQLite). Back this folder up. |
| Logs | `journalctl -u vikunja -f` |
| Service | `sudo systemctl restart vikunja` |

## Pulling upstream updates

```bash
git fetch upstream --tags
git merge v2.9.0        # or whichever release tag
./pi/deploy.sh
```

Database migrations run automatically when the new binary starts. Copy `/var/lib/vikunja/vikunja.db` somewhere safe first.
