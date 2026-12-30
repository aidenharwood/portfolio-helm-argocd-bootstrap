#!/usr/bin/env bash
# Blocks IPv6 between pods, and from pods to this machine.
#
# The cluster is IPv4-only, but Linux still gives every pod an fe80:: address on flannel's
# bridge (cni0), and k3s only enforces network policies on IPv4. Without this, a visitor in
# the public terminal can reach the node's SSH and any port of any other pod.
#
# Installs a systemd unit that drops IPv6 arriving on cni0, before k3s starts any pods. The
# machine's own IPv6 isn't touched. Safe to re-run. To undo it:
#   sudo systemctl disable --now no-pod-ipv6
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  exec sudo bash "$0" "$@"
fi

NFT=$(command -v nft || true)
if [ -z "$NFT" ]; then
  echo "no-pod-ipv6: nft not found; install it (apt install nftables) and re-run." >&2
  exit 1
fi

# Naming the table before deleting it makes this work whether or not it exists yet
cat > /etc/no-pod-ipv6.nft <<'RULES'
table bridge no-pod-ipv6
delete table bridge no-pod-ipv6
table bridge no-pod-ipv6 {
  chain prerouting {
    type filter hook prerouting priority -300; policy accept;
    meta ibrname "cni0" ether type ip6 counter drop
  }
}
RULES

cat > /etc/systemd/system/no-pod-ipv6.service <<UNIT
[Unit]
Description=Drop IPv6 from pods (network policies only cover IPv4)
After=nftables.service
Before=k3s.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=${NFT} -f /etc/no-pod-ipv6.nft
ExecStop=${NFT} delete table bridge no-pod-ipv6

[Install]
WantedBy=multi-user.target
UNIT

systemctl daemon-reload
systemctl enable no-pod-ipv6.service
systemctl restart no-pod-ipv6.service
echo "no-pod-ipv6: IPv6 from pods is now dropped."
