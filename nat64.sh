#!/usr/bin/env bash
#
# nat64.sh — reach IPv4-only sites on a network with working IPv6 but broken IPv4.
#
# Points your system resolver at public DNS64 servers (nat64.net). IPv4-only hosts
# (github.com, app.slack.com, clickup, x.com) get a synthesized IPv6 address that a
# public NAT64 gateway relays to the real IPv4 host. Dual-stack hosts are unaffected:
# the resolver returns their real AAAA and traffic goes direct.
#
#   ./nat64.sh on       enable the workaround
#   ./nat64.sh off      restore the network's own DNS
#   ./nat64.sh status   show current state and reachability
#
# macOS and Linux. Windows users: run nat64.ps1 instead.
#
# Caveat: nat64.net is a free, best-effort, third-party service. HTTPS/SSH stay
# encrypted end to end, but the operator sees which IPv4 hosts you reach, and DNS
# queries go to them in the clear. Turn it off when you leave the network.

set -euo pipefail

# Two independent operators: level66.services (German anycast) first, nat64.net second,
# so a single operator going down does not take you with it. There is no large-scale
# official public NAT64 service — see "Choosing a provider" in the README, and the
# provider list at https://nat64.xyz. Benchmark from where you are; geography is a poor
# predictor. For anything you depend on, run your own translator (Jool or TAYGA).
DNS64_RESOLVERS=(2001:67c:2960::64 2a00:1098:2b::1)

V4_ONLY_HOST="github.com"        # no AAAA — only reachable via NAT64 on a broken-v4 network
DUAL_STACK_HOST="www.google.com" # has AAAA — should always work, and go direct

RESOLV_CONF="/etc/resolv.conf"
RESOLV_BACKUP="/etc/resolv.conf.nat64-toggle.bak"

SUDO=""
[ "$(id -u)" -ne 0 ] && SUDO="sudo"

die() { printf 'error: %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

usage() {
  cat <<EOF
$(basename "$0") — reach IPv4-only sites on a network with working IPv6 but broken IPv4.

usage: $(basename "$0") {on|off|status}

  on       point your DNS at public DNS64 resolvers, then verify
  off      restore the network's own DNS, then verify
  status   show current state and reachability (default)

'on' and 'off' need root. Turn it off when you leave the network.
Windows: use nat64.ps1 instead.
EOF
}

# ---------------------------------------------------------------------------
# backend detection
#
# macos      networksetup                 (macOS)
# nmcli      NetworkManager               (most desktop Linux)
# resolvectl systemd-resolved             (servers, NM-less systemd systems)
# resolvconf plain /etc/resolv.conf       (everything else)
# ---------------------------------------------------------------------------

detect_backend() {
  case "$(uname -s)" in
    Darwin) echo macos; return ;;
    Linux)  ;;
    MINGW*|MSYS*|CYGWIN*)
      die "Windows detected — use nat64.ps1 (see README)" ;;
    *) die "unsupported OS: $(uname -s)" ;;
  esac

  if have nmcli && nmcli -t -f RUNNING general 2>/dev/null | grep -q running; then
    echo nmcli
  elif have resolvectl && systemctl is-active --quiet systemd-resolved 2>/dev/null; then
    echo resolvectl
  else
    echo resolvconf
  fi
}

# Interface carrying the default route — prefer IPv6, since that is the path that works.
linux_iface() {
  local dev
  dev=$(ip -6 route show default 2>/dev/null | awk '{ for (i=1;i<=NF;i++) if ($i=="dev") { print $(i+1); exit } }')
  [ -z "$dev" ] && dev=$(ip route show default 2>/dev/null | awk '{ for (i=1;i<=NF;i++) if ($i=="dev") { print $(i+1); exit } }')
  [ -n "$dev" ] || die "could not determine the default-route interface"
  printf '%s' "$dev"
}

# NetworkManager connection name bound to that interface.
nm_conn() {
  local dev name
  dev=$(linux_iface)
  name=$(nmcli -t -f NAME,DEVICE connection show --active 2>/dev/null \
         | awk -F: -v d="$dev" '$NF == d { sub(/:[^:]*$/, "", $0); print; exit }')
  [ -n "$name" ] || die "no active NetworkManager connection on $dev"
  printf '%s' "$name"
}

# The macOS network service name is not always "Wi-Fi" — resolve it from the hardware port.
mac_service() {
  local dev
  dev=$(networksetup -listallhardwareports \
        | awk '/Hardware Port: Wi-Fi/ { getline; print $2; exit }')
  [ -n "$dev" ] || die "no Wi-Fi hardware port found"

  networksetup -listnetworkserviceorder | awk -v dev="$dev" '
    /^\(\*?[0-9]+\)/ { name = $0; sub(/^\(\*?[0-9]+\) /, "", name) }
    $0 ~ "Device: " dev "\\)" { print name; exit }
  '
}

# ---------------------------------------------------------------------------
# per-backend apply / revert / report
# ---------------------------------------------------------------------------

backend_on() {
  case "$BACKEND" in
    macos)
      local svc; svc=$(mac_service)
      printf 'Setting DNS on "%s" (networksetup)...\n' "$svc"
      $SUDO networksetup -setdnsservers "$svc" "${DNS64_RESOLVERS[@]}"
      ;;
    nmcli)
      local con; con=$(nm_conn)
      printf 'Setting DNS on "%s" (NetworkManager)...\n' "$con"
      # ignore-auto-dns stops DHCP-provided resolvers from being consulted first,
      # which would hand back plain A records and defeat the whole thing.
      $SUDO nmcli connection modify "$con" \
        ipv6.dns "$(IFS=,; echo "${DNS64_RESOLVERS[*]}")" \
        ipv6.ignore-auto-dns yes \
        ipv4.ignore-auto-dns yes
      $SUDO nmcli connection up "$con" >/dev/null
      ;;
    resolvectl)
      local dev; dev=$(linux_iface)
      printf 'Setting DNS on %s (systemd-resolved)...\n' "$dev"
      $SUDO resolvectl dns "$dev" "${DNS64_RESOLVERS[@]}"
      ;;
    resolvconf)
      printf 'Rewriting %s...\n' "$RESOLV_CONF"
      [ -L "$RESOLV_CONF" ] && printf 'warning: %s is a symlink; a network manager may overwrite it\n' "$RESOLV_CONF"
      [ -f "$RESOLV_BACKUP" ] || $SUDO cp -p "$RESOLV_CONF" "$RESOLV_BACKUP"
      printf '# written by nat64-toggle — run "nat64.sh off" to restore\n%s\n' \
        "$(printf 'nameserver %s\n' "${DNS64_RESOLVERS[@]}")" \
        | $SUDO tee "$RESOLV_CONF" >/dev/null
      ;;
  esac
}

backend_off() {
  case "$BACKEND" in
    macos)
      local svc; svc=$(mac_service)
      printf 'Restoring DHCP-provided DNS on "%s"...\n' "$svc"
      $SUDO networksetup -setdnsservers "$svc" Empty
      ;;
    nmcli)
      local con; con=$(nm_conn)
      printf 'Restoring DHCP-provided DNS on "%s"...\n' "$con"
      $SUDO nmcli connection modify "$con" \
        ipv6.dns "" \
        ipv6.ignore-auto-dns no \
        ipv4.ignore-auto-dns no
      $SUDO nmcli connection up "$con" >/dev/null
      ;;
    resolvectl)
      local dev; dev=$(linux_iface)
      printf 'Reverting %s to its network-provided DNS...\n' "$dev"
      $SUDO resolvectl revert "$dev"
      ;;
    resolvconf)
      if [ -f "$RESOLV_BACKUP" ]; then
        printf 'Restoring %s from backup...\n' "$RESOLV_CONF"
        $SUDO cp -p "$RESOLV_BACKUP" "$RESOLV_CONF"
        $SUDO rm -f "$RESOLV_BACKUP"
      else
        die "no backup at $RESOLV_BACKUP — restore $RESOLV_CONF by hand"
      fi
      ;;
  esac
}

# Prints the resolvers currently in effect, one per line.
backend_servers() {
  case "$BACKEND" in
    macos)
      local out; out=$(networksetup -getdnsservers "$(mac_service)" 2>&1)
      printf '%s' "$out" | grep -q "aren't any" || printf '%s\n' "$out"
      ;;
    nmcli)
      nmcli -g IP6.DNS,IP4.DNS device show "$(linux_iface)" 2>/dev/null | tr '|' '\n' | grep -v '^$' || true
      ;;
    resolvectl)
      resolvectl dns "$(linux_iface)" 2>/dev/null | sed 's/^.*): //' | tr ' ' '\n' | grep -v '^$' || true
      ;;
    resolvconf)
      awk '/^nameserver/ { print $2 }' "$RESOLV_CONF" 2>/dev/null || true
      ;;
  esac
}

flush_dns() {
  case "$BACKEND" in
    macos)
      $SUDO dscacheutil -flushcache
      $SUDO killall -HUP mDNSResponder 2>/dev/null || true
      ;;
    *)
      have resolvectl && $SUDO resolvectl flush-caches 2>/dev/null || true
      ;;
  esac
}

# ---------------------------------------------------------------------------
# shared reporting
# ---------------------------------------------------------------------------

resolve_first() {
  local host=$1
  if have getent; then
    getent ahosts "$host" 2>/dev/null | awk '{ print $1; exit }'
  elif have dscacheutil; then
    dscacheutil -q host -a name "$host" 2>/dev/null \
      | awk '/^ipv6_address|^ip_address/ { print $2; exit }'
  elif have dig; then
    dig +short AAAA "$host" 2>/dev/null | head -1
  fi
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
  backend_on
  flush_dns
  printf '\nResolvers: %s\n\n' "${DNS64_RESOLVERS[*]}"
  probe "$V4_ONLY_HOST" || printf '  (if this fails, the NAT64 gateway may be down — try "%s off")\n' "$(basename "$0")"
  probe "$DUAL_STACK_HOST" || true
  cat <<'EOF'

Browsers with DNS-over-HTTPS in strict mode bypass the system resolver and will
still fail. Chrome: chrome://settings/security -> "Use secure DNS" -> off.
EOF
}

cmd_off() {
  backend_off
  flush_dns
  printf '\n'
  probe "$DUAL_STACK_HOST" || true
  probe "$V4_ONLY_HOST" || printf '  (expected while IPv4 is still broken on this network)\n'
  cat <<'EOF'

Re-enable "Use secure DNS" in your browser if you turned it off.
EOF
}

cmd_status() {
  local servers on=no
  servers=$(backend_servers)

  # Are our resolvers the ones in effect?
  for r in "${DNS64_RESOLVERS[@]}"; do
    printf '%s\n' "$servers" | grep -qF "$r" && on=yes && break
  done

  printf 'System:     %s (%s)\n' "$(uname -s)" "$BACKEND"
  case "$BACKEND" in
    macos)      printf 'Target:     %s\n' "$(mac_service)" ;;
    nmcli)      printf 'Target:     %s\n' "$(nm_conn)" ;;
    *)          printf 'Target:     %s\n' "$(linux_iface 2>/dev/null || echo '-')" ;;
  esac

  if [ "$on" = yes ]; then
    printf 'DNS:        %s\n' "$(printf '%s' "$servers" | tr '\n' ' ')"
    printf 'Workaround: ON\n'
  else
    printf 'DNS:        %s\n' "${servers:-network-provided}"
    printf 'Workaround: OFF\n'
  fi

  printf 'Resolved:   %s -> %s\n' "$V4_ONLY_HOST" "$(resolve_first "$V4_ONLY_HOST")"
  printf '\nReachability:\n'
  probe "$DUAL_STACK_HOST" || true
  probe "$V4_ONLY_HOST" || true
}

main() {
  BACKEND=$(detect_backend)

  case "${1:-status}" in
    on)             cmd_on ;;
    off)            cmd_off ;;
    status)         cmd_status ;;
    help|-h|--help) usage ;;
    *)              usage >&2; exit 1 ;;
  esac
}

main "$@"
