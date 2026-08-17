# nat64-toggle

[![License](https://img.shields.io/github/license/mauricios/nat64-toggle?color=blue)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-macOS%20%7C%20Linux%20%7C%20Windows-lightgrey)](#install)
[![Shell](https://img.shields.io/badge/shell-bash%20%7C%20powershell-89e051)](#usage)
[![Dependencies](https://img.shields.io/badge/dependencies-none-brightgreen)](#install)
[![Standards](https://img.shields.io/badge/RFC-6146%20%7C%206147-informational)](#references)
[![Last commit](https://img.shields.io/github/last-commit/mauricios/nat64-toggle)](https://github.com/mauricios/nat64-toggle/commits/main)
[![Stars](https://img.shields.io/github/stars/mauricios/nat64-toggle?style=flat)](https://github.com/mauricios/nat64-toggle)

**GitHub, Slack or X timing out while Google and YouTube load fine?** Your network's IPv4 is broken or absent, and those sites are IPv4-only. This fixes it in one command, using DNS64/NAT64.

Works on any network where **IPv6 works and IPv4 does not** — hotel and conference Wi-Fi, a congested ISP, an IPv6-only cloud instance or Kubernetes cluster, or a deliberately IPv6-only corporate LAN.

> ### 👉 Just want it fixed?
>
> **[Follow the simple setup guide →](SETUP.md)**
>
> Step-by-step instructions with no technical knowledge required, for Windows, Mac, iPhone, Android and Linux. Takes about two minutes. The rest of this page is the technical explanation.

```bash
./nat64.sh on       # enable
./nat64.sh off      # revert
./nat64.sh status   # inspect
```

macOS, Linux and Windows. No VPN, no daemon, no software installed — the only change is which resolver your system queries. If you'd rather not run a script, there are [manual instructions](#doing-it-manually) for every platform.

---

## Is this your problem?

You have a working link and a default route. Some destinations load normally; a specific, *consistent* set times out. It is the same set every time, across browsers and applications, and it does not change when you reconnect.

The split is not arbitrary. It falls exactly along whether the destination publishes an `AAAA` record.

### Reachable (dual-stack)

| | |
| --- | --- |
| **Search & social** | Google, YouTube, Facebook, Instagram, WhatsApp, LinkedIn, Bing, Yahoo, Wikipedia, Telegram |
| **Work & mail** | Gmail, Google Drive, Microsoft Teams, Outlook, Zoom, Dropbox, Notion, Salesforce, Zendesk |
| **Media** | Netflix, Spotify, Amazon, Medium, Apple |
| **Developer** | GitLab, Bitbucket, npm, PyPI, Docker Hub, ChatGPT, Claude |

### Unreachable (IPv4-only)

| | |
| --- | --- |
| **Social** | X / Twitter, Reddit, Discord, Twitch, TikTok |
| **Work** | Slack, Trello, Jira / Atlassian, ClickUp *(app)*, Figma |
| **Developer** | GitHub, Stack Overflow, OpenAI API |
| **Commerce & news** | PayPal, eBay, Shopify, WordPress.com, The New York Times, BBC |

### Split services

Adoption is often per-hostname rather than per-company, so one part of a product resolves and another does not:

| Has `AAAA` | No `AAAA` | Cause |
| --- | --- | --- |
| `clickup.com` | `app.clickup.com` | marketing site and application on different infrastructure |
| `raw.githubusercontent.com` | `github.com`, `api.github.com`, `codeload.github.com` | CDN-fronted assets are dual-stack; GitHub's own edge is not |
| `chatgpt.com` | `api.openai.com` | web property migrated, API not |

This is why the failure gets misdiagnosed as an outage or an account problem.

### Check any hostname

```bash
nslookup -type=AAAA github.com 2606:4700:4700::1111
```

```powershell
Resolve-DnsName github.com -Type AAAA -Server 2606:4700:4700::1111
```

Query a resolver you know is **not** performing DNS64, or every answer will look dual-stack. `has AAAA address` means the host is reachable on such a network; `can't find` means it is not.

> Lists measured 2026-08-16 against `2606:4700:4700::1111`. Adoption changes; the command above is authoritative.

### Error messages you will see

All of these are the same failure — a TCP connection to an IPv4-only host that never completes. Captured verbatim on an affected network:

```
curl: (7) Failed to connect to github.com port 443 after 7007 ms: Couldn't connect to server
```

```
fatal: unable to access 'https://github.com/git/git/': Failed to connect to
github.com port 443 after 75003 ms: Couldn't connect to server
```

```
ssh: connect to host github.com port 22: Operation timed out
ssh: connect to host github.com port 22: Network is unreachable
```

```
curl: (28) Connection timed out after 10005 milliseconds
```

Equivalents in other tools, all with the same root cause:

| Tool | Message |
| --- | --- |
| Chrome / Edge | `ERR_CONNECTION_TIMED_OUT`, `ERR_TIMED_OUT` |
| Firefox | *The connection has timed out* |
| Go modules | `dial tcp 140.82.113.4:443: i/o timeout` |
| Docker | `Get "https://registry-1.docker.io/v2/": dial tcp …: i/o timeout` |
| Git over SSH | `Connection closed by remote host` / `Operation timed out` |
| Slack desktop | *Having trouble connecting…* / stuck on the loading screen |

The distinguishing detail: **DNS resolves fine**. You get an IP address, and then nothing. A DNS failure would say `Could not resolve host` instead — that's a different problem, and this tool won't fix it.

---

## Common scenarios

### Hotel, café, airport or conference Wi-Fi

The most frequent case. The venue shares one public IPv4 address across every guest, and its NAT table fills up. Classic tell: it works in the morning and degrades through the day. You have no access to the equipment, so working around it client-side is the only option.

### IPv6-only cloud instances (AWS, Hetzner, Oracle, Vultr)

IPv4 addresses now cost money on most providers, so IPv6-only instances are a common cost saving. Then `git clone https://github.com/…` hangs, `go mod download` times out, and CI fails — because GitHub publishes no `AAAA` record. AWS, GCP and Azure all offer managed NAT64 for IPv6-only subnets; if you're on a provider that doesn't, or a plain VPS, this is the gap to fill.

### Kubernetes and Docker on IPv6-only clusters

Image pulls and `go get` fail inside pods while the node itself looks healthy. Note that Docker containers use their own resolver and usually have IPv6 disabled by default, so the host-level fix does not automatically reach them.

### Corporate or campus IPv6-only segments

Deliberate IPv6-only deployments are increasingly common in enterprise, university and lab networks. They normally provide NAT64 centrally — but not always for every VLAN, and guest segments are often overlooked.

### Mobile tethering and IPv6-only carriers

Carriers such as T-Mobile US run IPv6-only with 464XLAT, which usually works transparently. Tethering to a laptop can lose the CLAT that makes it transparent, exposing the same IPv4-only failures.

### ISPs with saturated CGNAT

Some residential and regional ISPs oversubscribe carrier-grade NAT badly enough to produce the same symptom at home, typically worst during evening peak hours.

### The network is simply misconfigured

An IPv4 uplink that died, or a firewall policy applied to IPv4 with no IPv6 equivalent. Nothing announces this to you — the network reports itself as connected, and only a subset of the internet is missing.

---

## Why the IPv4 path fails

Four distinct root causes produce an identical symptom. You generally cannot tell them apart from the client, and you cannot fix any of them from the client either.

**1. NAPT / CGNAT state exhaustion.** All clients share one public IPv4 address, giving a hard ceiling of ~64k concurrent mappings per (address, protocol) tuple for the entire population behind it. Translation entries for established TCP flows persist for hours. The result is load-correlated and time-varying: working early, degrading as the table fills, occasionally admitting a flow as entries expire. See [RFC 6598](https://www.rfc-editor.org/rfc/rfc6598) (shared address space) and [RFC 7021](https://www.rfc-editor.org/rfc/rfc7021) (impact of CGN on applications).

**2. IPv4 uplink failure.** The IPv4 and IPv6 control planes are independent. IPv6 typically arrives via prefix delegation and needs only forwarding; IPv4 additionally requires a working WAN lease or PPPoE session plus NAT state. When the v4 session dies, v6 is unaffected — so the network keeps *looking* up.

**3. IPv4-only filtering policy.** Firewall rule tables are per-address-family on essentially all platforms. A default-DROP IPv4 policy deployed without a matching IPv6 policy leaves IPv6 forwarding wide open. Captive portals frequently enforce only on IPv4 for the same reason.

**4. Deliberately IPv6-only networks.** Increasingly common and not a fault at all: IPv6-only cloud instances, enterprise and lab segments, and mobile carriers. Such networks signal themselves with DHCPv4 option 108 ([RFC 8925](https://www.rfc-editor.org/rfc/rfc8925)) and normally provide translation locally. Where they don't — or where you are on a segment that lost IPv4 unintentionally — you must supply it yourself.

### Why the client behaves this way

`getaddrinfo()` returns both families, and Happy Eyeballs v2 ([RFC 8305](https://www.rfc-editor.org/rfc/rfc8305)) races them, preferring IPv6. A dual-stack destination therefore succeeds over IPv6 with no visible delay. An IPv4-only destination yields only `A` records, so every connection candidate is on the dead path and the socket sits in `SYN_SENT` until timeout. Dropped SYNs produce no ICMP unreachable and no RST, which is why the failure looks like a hang rather than an error.

Distinguishing the local link from the path beyond it:

```bash
ping -c3 <default-gateway>                 # LAN IPv4 — typically fine
curl -4 -sS -m8 -o /dev/null -w "v4=%{http_code}\n" https://www.google.com
curl -6 -sS -m8 -o /dev/null -w "v6=%{http_code}\n" https://www.google.com
```

Same hostname, same moment. `v4` failing while `v6` returns `200` is conclusive.

---

## How the workaround works

Two mechanisms, neither requiring changes to applications.

### DNS64 — synthesis

Per [RFC 6147](https://www.rfc-editor.org/rfc/rfc6147), the resolver receives an `AAAA` query. If the authoritative response contains no `AAAA`, it re-queries for `A` and synthesizes an `AAAA` by embedding the 32-bit IPv4 address into a `/96` prefix, using the address format in [RFC 6052](https://www.rfc-editor.org/rfc/rfc6052) — either the Well-Known Prefix `64:ff9b::/96` or a Network-Specific Prefix belonging to the operator:

```
github.com  A     20.26.156.215   ->  0x14 0x1a 0x9c 0xd7

                  2a00:1098:2b::1:141a:9cd7
                                   ^^^^^^^^^
                                   IPv4 address, embedded verbatim
```

Critically, synthesis is conditional. When a real `AAAA` exists it is returned untouched (RFC 6147 §5.1.4), so dual-stack destinations never enter the translation path.

### NAT64 — translation

The NSP is advertised by the gateway operator, so packets addressed to it are forwarded natively over IPv6 to the translator. There, a stateful NAT64 ([RFC 6146](https://www.rfc-editor.org/rfc/rfc6146)) extracts the embedded IPv4 destination, rewrites the packet per the translation algorithm in [RFC 7915](https://www.rfc-editor.org/rfc/rfc7915), and applies NAPT against its own IPv4 pool, maintaining binding and session tables to reverse the process for return traffic.

The operationally significant consequence: **your traffic creates no IPv4 state on the local network.** It requires only IPv6 forwarding, which is precisely the part that still works. That is why this survives NAPT exhaustion that native IPv4 does not.

### Path selection in practice

Measured with the workaround active:

| Destination | Connects to | Path |
| --- | --- | --- |
| google, cloudflare, facebook, npm | their own IPv6 address | direct |
| github, slack | `2a00:1098:*` | via translator |

DNS *queries*, however, all go to the resolver operator — including for destinations subsequently reached directly. Query path and traffic path are independent.

### Why this is not CLAT

Mobile devices on IPv6-only carriers run 464XLAT ([RFC 6877](https://www.rfc-editor.org/rfc/rfc6877)): a client-side stateless translator that presents a synthetic IPv4 interface locally, so even IPv4 literals and `AF_INET` sockets work. macOS and iOS enable CLAT when they detect a NAT64 prefix via [RFC 7050](https://www.rfc-editor.org/rfc/rfc7050) discovery on a network with no IPv4 at all.

This tool provides no CLAT. It is DNS64 + NAT64 only, which is why anything that bypasses name resolution — an IPv4 literal, a hardcoded address — has no path. See [RFC 8683](https://www.rfc-editor.org/rfc/rfc8683) for the deployment trade-offs.

---

## Install

```bash
git clone https://github.com/mauricios/nat64-toggle.git
cd nat64-toggle
chmod +x nat64.sh
```

Optionally, on `PATH`:

```bash
ln -sf "$PWD/nat64.sh" ~/bin/nat64
```

**Windows:** clone or download, then open PowerShell **as administrator** in that directory.

---

## Usage

### macOS and Linux

```console
$ ./nat64.sh status
System:     Darwin (macos)
Target:     Wi-Fi
DNS:        network-provided
Workaround: OFF
Resolved:   github.com -> 140.82.114.3

Reachability:
  www.google.com     ok (http 200)
  github.com         UNREACHABLE

$ ./nat64.sh on
Setting DNS on "Wi-Fi" (networksetup)...

Resolvers: 2001:67c:2960::64 2a00:1098:2b::1

  github.com         ok (http 200)
  www.google.com     ok (http 200)
```

`on` and `off` require root. The platform and resolver backend are detected, not assumed:

| Platform | Backend |
| --- | --- |
| macOS | `networksetup` |
| Linux + NetworkManager | `nmcli` |
| Linux + systemd-resolved | `resolvectl` |
| Other Linux | `/etc/resolv.conf`, backed up first |

The macOS service name is read from the hardware port; on Linux the interface is taken from the IPv6 default route.

### Windows

```powershell
.\nat64.ps1 status
.\nat64.ps1 on
.\nat64.ps1 off
```

Administrator PowerShell required for `on` and `off`. If script execution is blocked:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

---

## Doing it manually

The script sets DNS servers and nothing else. Both resolvers are IPv6 addresses — that is expected:

```
2001:67c:2960::64
2a00:1098:2b::1
```

### macOS

**System Settings** → **Network** → **Wi-Fi** → **Details…** → **DNS**. Add both under *DNS Servers*, **OK**, **Apply**. Remove them to revert.

```bash
sudo networksetup -setdnsservers Wi-Fi 2001:67c:2960::64 2a00:1098:2b::1
sudo dscacheutil -flushcache && sudo killall -HUP mDNSResponder
```

```bash
# revert
sudo networksetup -setdnsservers Wi-Fi Empty
```

### Windows 11 / 10

**Settings** → **Network & Internet** → **Wi-Fi** → **Hardware properties** → **DNS server assignment** → **Edit** → **Manual** → enable **IPv6** → enter both → **Save**. Set back to *Automatic (DHCP)* to revert.

```powershell
Set-DnsClientServerAddress -InterfaceAlias 'Wi-Fi' -ServerAddresses '2001:67c:2960::64','2a00:1098:2b::1'
Clear-DnsClientCache
```

```powershell
# revert
Set-DnsClientServerAddress -InterfaceAlias 'Wi-Fi' -ResetServerAddresses
```

If IPv4-only hosts still fail, DHCP-supplied IPv4 resolvers are answering first. Disable IPv4 on the adapter, or let `nat64.ps1 on` print the exact command.

### Linux — NetworkManager

**Settings** → **Wi-Fi** → gear icon → **IPv6** tab → turn *Automatic* off next to *DNS*, enter both comma-separated, **Apply**, then reconnect.

```bash
nmcli connection modify "<name>" ipv6.dns "2001:67c:2960::64,2a00:1098:2b::1" ipv6.ignore-auto-dns yes ipv4.ignore-auto-dns yes
nmcli connection up "<name>"
```

```bash
# revert
nmcli connection modify "<name>" ipv6.dns "" ipv6.ignore-auto-dns no ipv4.ignore-auto-dns no
nmcli connection up "<name>"
```

`nmcli connection show --active` lists the connection name. `ignore-auto-dns` matters: DHCP-supplied resolvers would otherwise be consulted and return unsynthesized answers.

### Linux — systemd-resolved

```bash
sudo resolvectl dns wlan0 2001:67c:2960::64 2a00:1098:2b::1
sudo resolvectl flush-caches
```

```bash
# revert
sudo resolvectl revert wlan0
```

---

## Verifying the setting

### macOS

```bash
networksetup -getdnsservers Wi-Fi     # configured servers
scutil --dns | grep nameserver        # servers actually in use
```

GUI: **System Settings** → **Network** → **Wi-Fi** → **Details…** → **DNS**.

### Windows

```powershell
Get-DnsClientServerAddress -InterfaceAlias 'Wi-Fi'
ipconfig /all
```

GUI: **Settings** → **Network & Internet** → **Wi-Fi** → **Hardware properties** — *DNS server assignment* should read **Manual**.

### Linux

```bash
resolvectl status
nmcli device show | grep DNS
cat /etc/resolv.conf                  # may point at a local stub resolver
```

GUI: **Settings** → **Wi-Fi** → gear icon → **Details**.

### Functional check

```bash
curl -sS -m 10 -o /dev/null -w "github=%{http_code}\n" https://github.com
curl -s -o /dev/null -w "%{remote_ip}\n" https://github.com   # 2a00:1098… means translated
```

```powershell
(Invoke-WebRequest https://github.com -Method Head -UseBasicParsing).StatusCode
```

---

## Applications that bypass the system resolver

If `curl` succeeds but a browser does not, the browser is resolving over DNS-over-HTTPS in strict mode and never consults the system resolver — it obtains the real `A` record and stalls on the dead path.

| Browser | Setting |
| --- | --- |
| Chrome | `chrome://settings/security` → **Use secure DNS** → off |
| Edge | `edge://settings/privacy` → **Use secure DNS** → off |
| Firefox | `about:preferences#privacy` → **Enable DNS over HTTPS** → off |
| Safari | uses the system resolver; no change needed |

Restart the browser afterwards to clear cached failures. The same applies to any application with an embedded resolver — notably Docker containers, which use their own DNS and usually have IPv6 disabled.

---

## Limits

- **Name resolution is required.** IPv4 literals (`ssh 203.0.113.5`) never reach DNS, so nothing is synthesized. No CLAT, no path.
- **Source address changes.** IPv4-only servers observe the translator's address, not yours. Expect geolocation shifts, fraud/step-up prompts on financial services, geo-blocking, elevated CAPTCHA rates from shared-IP reputation, and failures against IP allowlists. **Disable before banking.**
- **Added latency**, proportional to your distance from the translator, regardless of destination.
- **`AF_INET`-only applications**, e.g. JVMs with `preferIPv4Stack=true`.
- **Non-TCP/UDP/ICMP protocols.** NAT64 translates those three; IPsec/ESP and GRE do not survive. WireGuard and OpenVPN over UDP do.
- **DNSSEC validation fails client-side** — synthesized records are unsigned by construction (RFC 6147 §3).
- **Address-referral protocols** — FTP active mode, SIP, some WebRTC candidate exchanges — carry IPv4 literals in payload and require an ALG.

---

## Choosing a provider

**There is no large-scale official public NAT64 service** — no Cloudflare, Google or Quad9 equivalent. The asymmetry is structural: a public resolver answers queries and carries no traffic, which is cheap to give away. A public NAT64 gateway *carries the traffic* and, because every relayed flow exits from the operator's own IPv4 addresses, functions as an open proxy. The operator absorbs the bandwidth cost, the abuse complaints, the blocklisting and the legal exposure. No major provider has been willing to take that on.

Google does operate public DNS64 at `2001:4860:4860::6464`, but it synthesizes using the Well-Known Prefix `64:ff9b::/96`, which is deliberately **not globally routed**. It is meant for networks that already run their own NAT64 and want managed DNS64. Used on its own it resolves fine and then fails to connect:

```
Google DNS64  github.com -> 64:ff9b::8c52:7003        connect: FAILED
nat64.net     github.com -> 2a00:1098:2c::5:141a:9cd7 connect: http=200
```

What exists instead is a handful of independent operators, catalogued at [nat64.xyz](https://nat64.xyz/) and [nat64.net/public-providers](https://nat64.net/public-providers). Measured from South America on 2026-08-16, downloading an 11 MB tarball from `codeload.github.com`:

| Operator | Location | DNS64 resolver | Throughput |
| --- | --- | --- | --- |
| [level66.services](https://level66.services/services/nat64/) | Germany, anycast | `2001:67c:2960::64` | **3.9 MB/s** |
| [nat64.net](https://nat64.net) (Kasper Dupont) | Germany | `2a00:1098:2b::1` | 2.7 MB/s |
| nat64.net | United Kingdom | `2a00:1098:2c::1` | 2.5 MB/s |
| [ZTVI](https://nat64.xyz/) | USA, Fremont | `2602:fc59:b0:9e::64` | 2.1 MB/s |
| nat64.net | Finland | `2a01:4f8:c2c:123f::1` | 0.9 MB/s |
| [Trex](https://www.trex.fi/2011/dns64.html) | Finland | `2001:67c:2b0::4` | 0.6 MB/s |
| ZTVI | USA, Chicago | `2602:fc59:11:1::64` | 0.15 MB/s (timed out) |

Geography is a poor predictor — the US gateways were slower from South America than the German anycast one. Benchmark from where you actually are.

All of these are volunteer or small-operator services offered free, with no SLA. Any of them can disappear without notice.

### If you need reliability, run your own

For anything you depend on, the answer is not a better free gateway — it is your own translator on a dual-stack VPS, which costs a few dollars a month and gives you a dedicated exit address, no shared-IP reputation, and no third party in the path:

- **[Jool](https://nicmx.github.io/Jool/)** — in-kernel SIIT/NAT64 for Linux, the most widely deployed option
- **[TAYGA](http://www.litech.org/tayga/)** — userspace, simpler to run, lower throughput

Major clouds also provide NAT64 natively for IPv6-only subnets — AWS NAT Gateway and Google Cloud NAT both support it — but for your own workloads, not as a public service.

If your problem is broader than name-resolvable HTTPS, a WireGuard tunnel to a VPS is the more general fix: it carries IPv4 literals and non-TCP protocols that NAT64 cannot.

---

## Privacy and trust

The default resolvers are the free public gateways operated by [nat64.net](https://nat64.net) — best-effort, no SLA, and subject to withdrawal.

Dual-stack destinations bypass the translator entirely. IPv4-only destinations are relayed and remain TLS-encrypted end to end; the operator observes destination addresses, ports and timing, plus all DNS queries in cleartext.

Point `DNS64_RESOLVERS` (`$Dns64Resolvers` on Windows) at your own translator to remove the third party — see [Choosing a provider](#choosing-a-provider).

---

## Revert when leaving the network

```bash
./nat64.sh off
```

Otherwise every IPv4-only destination continues transiting the translator on subsequent networks.

---

## FAQ

### Why does GitHub not work but Google does?

GitHub publishes no `AAAA` record, so it is reachable only over IPv4. Google is dual-stack. On a network where IPv4 is broken or absent, your machine silently uses IPv6 for Google and has no working path to GitHub at all. Nothing is wrong with either your machine or GitHub.

### Why do some websites load and others time out on the same Wi-Fi?

The split follows whether each site has an IPv6 address. Sites that do keep working; IPv4-only sites hang. See the [measured lists above](#is-this-your-problem) and the [per-hostname lookup](#check-any-hostname) to check any site yourself.

### Does GitHub support IPv6?

Not for `github.com`, `api.github.com` or `codeload.github.com` as of August 2026. Some GitHub-adjacent hostnames do — `raw.githubusercontent.com` is CDN-fronted and dual-stack — which is why parts of GitHub appear to work. It has been [requested since 2021](https://github.com/orgs/community/discussions/10539).

### Does Slack / X / Reddit / Stack Overflow support IPv6?

No. All are IPv4-only, along with Discord, Twitch, Trello, Jira, PayPal, eBay and others in the [list above](#unreachable-ipv4-only).

### How do I clone from GitHub on an IPv6-only server?

Configure a DNS64 resolver so `github.com` resolves to a synthesized IPv6 address routed through a NAT64 gateway. That is exactly what `./nat64.sh on` does; the [manual instructions](#doing-it-manually) show the same change by hand. Both HTTPS and SSH clones work afterwards.

### Is this a VPN?

No. Nothing is installed and no tunnel is created. The only change is which DNS resolver your system queries. Dual-stack traffic continues to go directly to its destination; only IPv4-only traffic is relayed.

### Is it safe? Can the gateway read my traffic?

Your TLS is end to end — the translator rewrites packet headers, not payloads, so it cannot read HTTPS or SSH content. It can see which IPv4 hosts you connect to, when, and on which ports, and the DNS64 resolver sees all your lookups in cleartext. See [Privacy and trust](#privacy-and-trust).

### Will it slow down my connection?

Only for IPv4-only destinations, which detour via the translator. Measured throughput for the public gateways is in [Choosing a provider](#choosing-a-provider) — the fastest managed about 3.9 MB/s, fine for development work. Dual-stack traffic is unaffected because it never touches the gateway.

### Why does my browser still fail after enabling this?

The browser is almost certainly using DNS-over-HTTPS in strict mode, which bypasses your system resolver entirely. Turn off *Secure DNS* — see [Applications that bypass the system resolver](#applications-that-bypass-the-system-resolver). A reliable tell is `curl` succeeding while the browser does not.

### Can I fix the network instead?

Only if you control it. The fix is for the operator to restore IPv4, or to deploy NAT64/DNS64 properly. As a client you cannot repair NAT exhaustion, a dead uplink, or someone else's firewall policy.

### Does this work on Windows / macOS / Linux?

All three. The script covers macOS and Linux, `nat64.ps1` covers Windows, and there are [manual instructions](#doing-it-manually) for each if you prefer not to run a script.

### Is there an official public NAT64 service from Google or Cloudflare?

No. Google runs public DNS64 but synthesizes with the Well-Known Prefix `64:ff9b::/96`, which is not globally routed and therefore unusable on its own. Only independent operators offer full public NAT64 — see [Choosing a provider](#choosing-a-provider) for why, and for the alternatives.

### What if I need IPv4 literals or a VPN protocol to work?

DNS64/NAT64 only helps traffic that goes through name resolution. For IPv4 literals, `AF_INET`-only applications or IPsec/GRE, you need CLAT ([RFC 6877](https://www.rfc-editor.org/rfc/rfc6877)) or a tunnel to a dual-stack host. See [Limits](#limits).

### How do I undo it?

`./nat64.sh off`, or set your DNS back to automatic in network settings. Nothing else is changed, so there is nothing else to clean up.

---

## References

### Standards

| RFC | Title |
| --- | --- |
| [6144](https://www.rfc-editor.org/rfc/rfc6144) | Framework for IPv4/IPv6 Translation |
| [6146](https://www.rfc-editor.org/rfc/rfc6146) | Stateful NAT64 |
| [6147](https://www.rfc-editor.org/rfc/rfc6147) | DNS64 |
| [6052](https://www.rfc-editor.org/rfc/rfc6052) | IPv6 Addressing of IPv4/IPv6 Translators |
| [7915](https://www.rfc-editor.org/rfc/rfc7915) | IP/ICMP Translation Algorithm |
| [6877](https://www.rfc-editor.org/rfc/rfc6877) | 464XLAT: Combination of Stateful and Stateless Translation |
| [7050](https://www.rfc-editor.org/rfc/rfc7050) | Discovery of the IPv6 Prefix Used for IPv6 Address Synthesis |
| [8683](https://www.rfc-editor.org/rfc/rfc8683) | Additional Deployment Guidelines for NAT64/464XLAT |
| [8925](https://www.rfc-editor.org/rfc/rfc8925) | IPv6-Only Preferred Option for DHCPv4 |
| [8305](https://www.rfc-editor.org/rfc/rfc8305) | Happy Eyeballs Version 2 |
| [6598](https://www.rfc-editor.org/rfc/rfc6598) | IANA-Reserved IPv4 Prefix for Shared Address Space (CGNAT) |
| [7021](https://www.rfc-editor.org/rfc/rfc7021) | Assessing the Impact of Carrier-Grade NAT on Network Applications |

### Reported occurrences

- [GitHub Discussion #10539 — IPv6 support for cloning Git repositories](https://github.com/orgs/community/discussions/10539) — long-running request for `AAAA` records on `github.com`.
- [GitHub Discussion #151477 — centralized tracking of IPv6 support for GitHub services](https://github.com/orgs/community/discussions/151477) — notes the inconsistent per-hostname coverage described above.
- [Using GitHub from IPv6-only hosts](https://mortzu.de/posts/2026-01-24-github-ipv6/) — independent write-up of the same problem and the same class of workaround.
- [Apple — IPv6-only Networks](https://developer.apple.com/support/ipv6/) and [Supporting IPv6-only Networks](https://developer.apple.com/news/?id=05042016a) — since June 2016 all App Store submissions must function on DNS64/NAT64 networks, which is why this translation path is well-exercised on Apple platforms.

### Measurement

- [whynoipv6.com](https://whynoipv6.com/) — tracks IPv6 support across top sites; useful for checking whether a given service has since added `AAAA` records.
- [Google IPv6 adoption statistics](https://www.google.com/intl/en/ipv6/statistics.html) — client-side adoption over time.
- [APNIC IPv6 measurement](https://stats.labs.apnic.net/ipv6) — per-country and per-ASN deployment.

---

## License

MIT — see [LICENSE](LICENSE).
