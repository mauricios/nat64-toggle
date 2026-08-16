# nat64-toggle

Reach IPv4-only sites from a network where **IPv6 works but IPv4 is broken**.

One script, three commands, no VPN, no client software:

```bash
./nat64.sh on       # enable the workaround
./nat64.sh off      # restore normal DNS
./nat64.sh status   # show current state and reachability
```

## The problem this solves

Some networks — hotels, conference Wi-Fi, congested ISPs — hand out working IPv6 while their IPv4 path is dead or unusable. When that happens you get a confusing half-broken internet:

| Loads fine | Times out |
| --- | --- |
| Google, Netflix, Cloudflare, most CDNs | GitHub, Slack, ClickUp, X/Twitter |

The pattern is not random. The sites that work publish an `AAAA` record and are reachable over IPv6. The sites that fail are **IPv4-only**, so with IPv4 broken they have no path at all.

A frequent cause is NAT exhaustion. A single public IPv4 address supports roughly 64k concurrent flows for the *entire* network, and NAT entries linger for hours. That produces a distinctive daily pattern: fine in the morning, degrading through the afternoon, brief moments where a connection slips through.

## How it works

Two pieces, neither of which requires touching your applications:

**DNS64** — you point your resolver at a DNS64 server. When you look up an IPv4-only host, it fetches the `A` record and synthesizes an `AAAA` by embedding those 32 bits into the last 32 bits of a `/96` prefix it controls:

```
github.com  A     20.26.156.215   ->  0x14 0x1a 0x9c 0xd7

                  2a00:1098:2b::1:141a:9cd7
                                   ^^^^^^^^^
                                   the IPv4 address, in hex
```

**NAT64** — your machine sends ordinary IPv6 to that address. The prefix routes to a NAT64 gateway, which strips it, recovers `20.26.156.215`, rewrites the packet as IPv4 from its own public address, and relays the reply back. Same mechanics as the NAT in your router, just translating between address families.

The upshot: your traffic leaves over IPv6 and creates **zero NAT state on the broken network**, which is exactly why it keeps working when native IPv4 does not.

Payloads are never touched, so TLS stays end to end.

## Install

```bash
git clone https://github.com/mauricios/nat64-toggle.git
cd nat64-toggle
chmod +x nat64.sh
```

Optionally put it on your `PATH`:

```bash
ln -sf "$PWD/nat64.sh" ~/bin/nat64
```

## Usage

```console
$ ./nat64.sh status
Service:   Wi-Fi
DNS:       DHCP-provided (workaround OFF)
Resolved:  github.com -> 140.82.114.3

Reachability:
  www.google.com     ok (http 200)
  github.com         UNREACHABLE

$ ./nat64.sh on
Enabling DNS64 on "Wi-Fi"...

Resolvers: 2a00:1098:2b::1 2a01:4f8:c2c:123f::1

  github.com         ok (http 200)
  www.google.com     ok (http 200)
```

`on` and `off` prompt for `sudo` because they change the system resolver. After switching, the script probes an IPv4-only host and a dual-stack host so you can see immediately whether it took effect.

The Wi-Fi service name is detected from the hardware port rather than hardcoded, so it works on Macs where that network service has been renamed.

## Browsers with DNS-over-HTTPS

If a browser has **Secure DNS in strict mode**, it never consults the system resolver, so it never sees the DNS64 answers — it resolves the real IPv4 address and hangs. `curl` will work while the browser does not.

In Chrome: `chrome://settings/security` → **Use secure DNS** → off. Firefox: `about:preferences#privacy` → **Enable DNS over HTTPS** → off. Safari uses the system resolver and needs no change.

## Limits

- **Only hostnames work.** Connecting to a bare IPv4 literal (`ssh 203.0.113.5`) skips DNS entirely, so nothing synthesizes an address for it.
- **DNSSEC validation fails client-side**, because the synthesized records are forged by design.
- **Protocols that embed IPv4 addresses in their payload** (FTP active mode, some SIP) need an ALG to work.
- **macOS only.** The technique is portable, but the script uses `networksetup`.

## Privacy and trust

The default resolvers are the free public gateways run by [nat64.net](https://nat64.net). It is a best-effort volunteer service with no SLA, and it can disappear.

Dual-stack hosts are unaffected — the resolver returns their real `AAAA` and traffic goes direct, never touching the gateway. Only IPv4-only destinations are relayed, and those stay TLS-encrypted end to end. What the operator can observe is **which** IPv4 hosts you reach and when, plus your DNS queries in the clear.

That is a reasonable trade for getting work done from a hotel. It is not a substitute for a VPN, and it is worth thinking twice before routing sensitive internal services through it.

Point `DNS64_RESOLVERS` at your own gateway if you would rather not depend on a third party.

## Turn it off when you leave

```bash
./nat64.sh off
```

Otherwise every IPv4-only destination keeps transiting the gateway on every network you join afterwards.

## License

MIT — see [LICENSE](LICENSE).
