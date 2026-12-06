#!/bin/bash
# One-time setup on the Raspberry Pi: service user, config, systemd unit.
# Run on the Pi as root (deploy.sh does this for you on the first deploy).
# Safe to re-run: it never overwrites an existing config, so the secret
# (which signs login sessions) survives and nobody gets logged out.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "run as root" >&2; exit 1; }

PUBLIC_URL="${1:?usage: setup-pi.sh <public-url, e.g. http://192.168.86.23:3456/>}"

id vikunja >/dev/null 2>&1 || useradd --system --home-dir /var/lib/vikunja --shell /usr/sbin/nologin vikunja
install -d -o vikunja -g vikunja -m 700 /var/lib/vikunja /var/lib/vikunja/files
install -d -o root -g vikunja -m 750 /etc/vikunja

if [ ! -f /etc/vikunja/config.yml ]; then
  # Fixed secret: Vikunja generates a random one per start when unset, which
  # would log everyone out on every restart/deploy.
  SECRET="$(head -c 48 /dev/urandom | base64 | tr -d '\n/+=')"
  cat > /etc/vikunja/config.yml <<EOF
service:
  secret: "${SECRET}"
  interface: ":3456"
  publicurl: "${PUBLIC_URL}"
  rootpath: "/var/lib/vikunja"
  timezone: "Africa/Johannesburg"
  # On so you can create your account in the browser; turn it off afterwards
  # (set to false and restart) before making the site public.
  enableregistration: true
database:
  type: "sqlite"
  path: "/var/lib/vikunja/vikunja.db"
files:
  basepath: "/var/lib/vikunja/files"
log:
  path: "/var/lib/vikunja/logs"
  standard: "stdout"
  http: "off"
EOF
  chown root:vikunja /etc/vikunja/config.yml
  chmod 640 /etc/vikunja/config.yml
fi

# Own unit instead of the repo's vikunja.service: that one uses systemd
# directives newer than Buster's systemd 241 and points at /usr/local/bin.
cat > /etc/systemd/system/vikunja.service <<'EOF'
[Unit]
Description=Vikunja (KeeganFargher fork)
After=network-online.target
Wants=network-online.target

[Service]
User=vikunja
Group=vikunja
WorkingDirectory=/var/lib/vikunja
ExecStart=/opt/vikunja/vikunja
Restart=always
RestartSec=2s
UMask=0077
# Same mitigation the upstream unit ships (MPTCP kernel bug).
Environment=GODEBUG=multipathtcp=0

[Install]
WantedBy=multi-user.target
EOF

install -d -m 755 /opt/vikunja
systemctl daemon-reload
systemctl enable vikunja >/dev/null
echo "setup ok"
