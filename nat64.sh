#!/usr/bin/env bash
#
# nat64.sh — reach IPv4-only sites from a network with working IPv6 but broken IPv4.
#
# Points the Wi-Fi service at public DNS64 resolvers (nat64.net). IPv4-only hosts
# (github.com, app.slack.com, clickup, x.com) get a synthesized IPv6 address that a
# public NAT64 gateway relays to the real IPv4 host. Dual-stack hosts are unaffected:
# the resolver returns their real AAAA and traffic goes direct.
#
#   ./nat64.sh on       enable the workaround
#   ./nat64.sh off      restore DHCP-provided DNS
#   ./nat64.sh status   show current state and reachability
#
# Caveat: nat64.net is a free, best-effort, third-party service. HTTPS/SSH stay
# encrypted end to end, but the operator sees which IPv4 hosts you reach, and DNS
# queries go to them in the clear. Turn it off when you leave the network.

set -euo pipefail

# Fastest two gateways as measured on this machine (~3.4 and ~3.2 MB/s).
DNS64_RESOLVERS=(2a00:1098:2b::1 2a01:4f8:c2c:123f::1)

V4_ONLY_HOST="github.com"     # no AAAA — only reachable via NAT64 here
DUAL_STACK_HOST="www.google.com"

SUDO=""
[ "$(id -u)" -ne 0 ] && SUDO="sudo"

die() { printf 'error: %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<EOF
$(basename "$0") — reach IPv4-only sites on a network with working IPv6 but broken IPv4.

usage: $(basename "$0") {on|off|status}

  on       point Wi-Fi DNS at public DNS64 resolvers, then verify
  off      restore DHCP-provided DNS, then verify
  status   show current state and reachability (default)

'on' and 'off' need sudo. Turn it off when you leave the network.
EOF
}

# The service name is not always "Wi-Fi" — resolve it from the hardware port.
wifi_service() {
  local dev
  dev=$(networksetup -listallhardwareports \
        | awk '/Hardware Port: Wi-Fi/ { getline; print $2; exit }')
  [ -n "$dev" ] || die "no Wi-Fi hardware port found"

  networksetup -listnetworkserviceorder | awk -v dev="$dev" '
    /^\(\*?[0-9]+\)/ { name = $0; sub(/^\(\*?[0-9]+\) /, "", name) }
    $0 ~ "Device: " dev "\\)" { print name; exit }
  '
}

flush_dns() {
  $SUDO dscacheutil -flushcache
  $SUDO killall -HUP mDNSResponder 2>/dev/null || true
}

probe() {
  local host=$1 code
  code=$(curl -s -m 10 -o /dev/null -w '%{http_code}' "https://$host" 2>/dev/null || true)
  if [ "$code" = "000" ] || [ -z "$code" ]; then
    printf '  %-18s UNREACHABLE\n' "$host"
    return 1
  fi
  printf '  %-18s ok (http %s)\n' "$host" "$code"
}

cmd_on() {
  local svc=$1
  printf 'Enabling DNS64 on "%s"...\n' "$svc"
  $SUDO networksetup -setdnsservers "$svc" "${DNS64_RESOLVERS[@]}"
  flush_dns
  printf '\nResolvers: %s\n\n' "${DNS64_RESOLVERS[*]}"
  probe "$V4_ONLY_HOST" || printf '  (if this fails, the NAT64 gateway may be down — try ./nat64.sh off)\n'
  probe "$DUAL_STACK_HOST" || true
  cat <<'EOF'

Chrome: set chrome://settings/security -> "Use secure DNS" to OFF.
Strict DoH bypasses the system resolver, so Chrome will not see these answers.
EOF
}

cmd_off() {
  local svc=$1
  printf 'Restoring DHCP-provided DNS on "%s"...\n' "$svc"
  $SUDO networksetup -setdnsservers "$svc" Empty
  flush_dns
  printf '\n'
  probe "$DUAL_STACK_HOST" || true
  probe "$V4_ONLY_HOST" || printf '  (expected while IPv4 is still broken on this network)\n'
  cat <<'EOF'

Chrome: re-enable "Use secure DNS" at chrome://settings/security if you want it back.
EOF
}

cmd_status() {
  local svc=$1 dns
  dns=$(networksetup -getdnsservers "$svc" 2>&1)

  printf 'Service:   %s\n' "$svc"
  if printf '%s' "$dns" | grep -q "aren't any"; then
    printf 'DNS:       DHCP-provided (workaround OFF)\n'
  else
    printf 'DNS:       %s\n' "$(printf '%s' "$dns" | tr '\n' ' ')"
    printf 'Workaround: ON\n'
  fi

  printf 'Resolved:  %s -> %s\n' "$V4_ONLY_HOST" \
    "$(dscacheutil -q host -a name "$V4_ONLY_HOST" \
       | awk '/^ipv6_address|^ip_address/ { print $2; exit }')"
  printf '\nReachability:\n'
  probe "$DUAL_STACK_HOST" || true
  probe "$V4_ONLY_HOST" || true
}

main() {
  local svc
  svc=$(wifi_service)
  [ -n "$svc" ] || die "could not determine the Wi-Fi service name"

  case "${1:-status}" in
    on)     cmd_on "$svc" ;;
    off)    cmd_off "$svc" ;;
    status) cmd_status "$svc" ;;
    help|-h|--help) usage ;;
    *)      usage >&2; exit 1 ;;
  esac
}

main "$@"
