#!/bin/bash
# Build this working tree (uncommitted edits included) and deploy it to the Pi.
#   Run from Git Bash:  ./pi/deploy.sh
#
# Why the build is split:
#   - Frontend is built here on the PC: Node 24 has no 32-bit ARM builds, and the
#     output is plain static files that don't care about CPU type.
#   - Backend is compiled on the Pi itself: it needs cgo for SQLite, and the Pi's
#     own gcc links against the Pi's old glibc (2.28), so the binary always runs
#     there. Cross-compiling would need a toolchain pinned to that glibc.
set -euo pipefail

PI="pi@192.168.86.23"
SSH=(ssh -i "$HOME/.ssh/id_ed25519_pi" -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=15)
PUBLIC_URL="http://192.168.86.23:3456/"
SRC_DIR="/home/pi/vikunja-src"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"

VERSION="$(git describe --tags --always --abbrev=10)$(git diff --quiet HEAD -- . ':!frontend/src/version.json' || echo -dirty)"
echo "== version $VERSION"

echo "== building frontend"
# The UI shows this version; restore the tracked file afterwards so it never
# shows up as a change you made.
trap 'git checkout -q -- frontend/src/version.json' EXIT
printf '{"VERSION": "%s"}\n' "$VERSION" > frontend/src/version.json
(cd frontend && PUPPETEER_SKIP_DOWNLOAD=true CYPRESS_INSTALL_BINARY=0 pnpm install --frozen-lockfile --silent && pnpm run build >/dev/null)
[ -f frontend/dist/index.html ] || { echo "frontend build produced no dist/index.html" >&2; exit 1; }

echo "== uploading source"
# Tracked + new (non-ignored) files, minus the frontend sources the Pi doesn't
# need, plus the built dist that gets embedded into the binary.
{ git ls-files -co --exclude-standard | grep -v '^frontend/' ; echo frontend/embed.go; find frontend/dist -type f; } \
  | tar -czf - -T - \
  | "${SSH[@]}" "$PI" "rm -rf $SRC_DIR.new && mkdir -p $SRC_DIR.new && tar -xzf - -C $SRC_DIR.new && rm -rf $SRC_DIR && mv $SRC_DIR.new $SRC_DIR"

echo "== compiling on the Pi (first run ~15-25 min, later runs a few minutes)"
"${SSH[@]}" "$PI" "set -e
  cd $SRC_DIR
  export PATH=/usr/local/go/bin:\$PATH CGO_ENABLED=1
  go build -tags osusergo -ldflags '-s -w -X \"code.vikunja.io/api/pkg/version.Version=$VERSION\"' -o vikunja.bin .
  sudo bash pi/setup-pi.sh '$PUBLIC_URL'
  sudo install -m 755 vikunja.bin /opt/vikunja/vikunja
  sudo systemctl restart vikunja
  for i in \$(seq 1 60); do
    if curl -fsS -m 3 http://127.0.0.1:3456/api/v1/info >/tmp/vikunja-info.json 2>/dev/null; then
      echo; echo \"== live: \$(grep -o '\"version\":\"[^\"]*\"' /tmp/vikunja-info.json)\"; exit 0
    fi
    sleep 2
  done
  echo 'Vikunja did not answer within 2 minutes' >&2
  sudo journalctl -u vikunja -n 40 --no-pager >&2
  exit 1" 2>&1 | grep -v -E "post-quantum|store now|pq.html"

echo "== open $PUBLIC_URL"
