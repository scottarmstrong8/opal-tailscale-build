#!/bin/sh
# Install/update Tailscale on a GL.iNet GL-SFT1200 (Opal).
set -eu

REPO="scottarmstrong8/opal-tailscale-build"
RELEASE_BASE="https://github.com/$REPO/releases/latest/download"
DAEMON="tailscaled-opal-mipsle-hardfloat"
HELPER="set-exit-node-opal-mipsle-hardfloat"
TMP="/tmp/opal-tailscale-install.$$"
BACKUP="/overlay/backups/opal-tailscale-$(date +%Y%m%d-%H%M%S)"

usage() {
    echo "Usage: $0 --exit-node <tailscale-ip>"
    exit 2
}

[ "$(id -u)" = "0" ] || { echo "ERROR: Run as root." >&2; exit 1; }
[ "$#" -eq 2 ] || usage
[ "$1" = "--exit-node" ] || usage
EXIT_NODE="$2"

# Validate the supplied address before downloading or changing anything.
if command -v ip >/dev/null 2>&1; then
    case "$EXIT_NODE" in
        *[!0-9.]*|'') echo "ERROR: Exit-node must be an IPv4 Tailscale address." >&2; exit 2 ;;
    esac
    OLD_IFS="$IFS"; IFS=.; set -- $EXIT_NODE; IFS="$OLD_IFS"
    [ "$#" -eq 4 ] || { echo "ERROR: Invalid IPv4 address." >&2; exit 2; }
    for octet in "$@"; do
        case "$octet" in ''|*[!0-9]*) echo "ERROR: Invalid IPv4 address." >&2; exit 2 ;; esac
        [ "$octet" -le 255 ] 2>/dev/null || { echo "ERROR: Invalid IPv4 address." >&2; exit 2; }
    done
else
    echo "ERROR: ip utility not found; cannot validate target router." >&2
    exit 1
fi

[ -x /overlay/tailscaled ] || echo "No existing daemon found; installing a fresh daemon."
[ -d /overlay ] || { echo "ERROR: This does not look like the Opal overlay filesystem." >&2; exit 1; }

if command -v wget >/dev/null 2>&1; then
    fetch() { wget -q -O "$2" "$1"; }
elif command -v curl >/dev/null 2>&1; then
    fetch() { curl -fsSL "$1" -o "$2"; }
elif command -v uclient-fetch >/dev/null 2>&1; then
    fetch() { uclient-fetch -q -O "$2" "$1"; }
else
    echo "ERROR: Need wget, curl, or uclient-fetch to download release files." >&2
    exit 1
fi

mkdir -p "$TMP"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT HUP INT TERM

echo "Downloading latest published Opal release..."
for asset in "$DAEMON" "$HELPER" tailscale.init firewall.user.snippet SHA256SUMS; do
    echo "  $asset"
    fetch "$RELEASE_BASE/$asset" "$TMP/$asset"
done

echo "Verifying release checksums..."
(
    cd "$TMP"
    sha256sum -c SHA256SUMS
)

[ -s "$TMP/$DAEMON" ] && [ -s "$TMP/$HELPER" ] || {
    echo "ERROR: A downloaded binary is empty." >&2
    exit 1
}

mkdir -p "$BACKUP"
for path in /overlay/tailscaled /overlay/set-exit-node /etc/init.d/tailscale /etc/firewall.user; do
    if [ -e "$path" ]; then
        cp -p "$path" "$BACKUP/$(basename "$path")"
    fi
done
echo "Backups saved in $BACKUP"

# Stage on the same filesystem, then atomically replace the executable files.
cp "$TMP/$DAEMON" /overlay/tailscaled.new
cp "$TMP/$HELPER" /overlay/set-exit-node.new
chmod 755 /overlay/tailscaled.new /overlay/set-exit-node.new

# Stop the supervised daemon before replacing its executable.
if [ -x /etc/init.d/tailscale ]; then
    /etc/init.d/tailscale stop || true
fi

mv -f /overlay/tailscaled.new /overlay/tailscaled
mv -f /overlay/set-exit-node.new /overlay/set-exit-node
cp "$TMP/tailscale.init" /etc/init.d/tailscale
chmod 755 /etc/init.d/tailscale

# Add the NAT rule to firewall.user once, preserving all existing content.
touch /etc/firewall.user
if ! grep -q 'opal-tailscale-exit-node-nat' /etc/firewall.user; then
    {
        echo
        echo '# opal-tailscale-exit-node-nat'
        cat "$TMP/firewall.user.snippet"
    } >> /etc/firewall.user
fi

/etc/init.d/tailscale enable
/etc/init.d/tailscale start

# Apply the NAT rule immediately; firewall.user keeps it across firewall reloads.
iptables -t nat -C POSTROUTING -o tailscale0 -j MASQUERADE 2>/dev/null ||
    iptables -t nat -A POSTROUTING -o tailscale0 -j MASQUERADE

# Set the selected exit node through the daemon's local API. Tailscale persists it.
sleep 2
/overlay/set-exit-node "$EXIT_NODE"

echo
echo "===== Verification ====="
ubus call service list '{"name":"tailscale"}'
ip addr show tailscale0
ip route get 1.1.1.1
iptables -t nat -C POSTROUTING -o tailscale0 -j MASQUERADE

echo
echo "Installation complete. Backup: $BACKUP"
