# nat64-toggle

**Some websites won't load, but others work fine?** If you're on hotel, café, or conference Wi-Fi, this might fix it.

```bash
./nat64.sh on       # enable the fix
./nat64.sh off      # undo it
./nat64.sh status   # check what's going on
```

Works on **macOS, Linux and Windows**. No VPN, no software installed, no admin knowledge required. If you'd rather not run a script at all, there are [click-by-click instructions](#doing-it-manually) for every operating system further down.

---

## Is this your problem?

You're connected to Wi-Fi. It says you're online. Your browser loads plenty of sites. But a specific set of them just spins forever and times out — and it's the *same* set every time.

That's the signature. It isn't random slowness, and it isn't "the internet is down." The sites split into two fixed groups:

### Sites that keep working

| | |
| --- | --- |
| **Search & social** | Google, YouTube, Facebook, Instagram, WhatsApp, LinkedIn, Bing, Yahoo, Wikipedia, Telegram |
| **Work & mail** | Gmail, Google Drive, Microsoft Teams, Outlook, Zoom, Dropbox, Notion, Salesforce, Zendesk |
| **Media** | Netflix, Spotify, Amazon, Medium, Apple |
| **Developer** | GitLab, Bitbucket, npm, PyPI, Docker Hub, ChatGPT, Claude |

### Sites that break

| | |
| --- | --- |
| **Social** | X / Twitter, Reddit, Discord, Twitch, TikTok |
| **Work** | Slack, Trello, Jira / Atlassian, ClickUp *(the app)*, Figma |
| **Developer** | GitHub, Stack Overflow, OpenAI API |
| **Shopping & news** | PayPal, eBay, Shopify, WordPress.com, The New York Times, BBC |

If your experience looks like those two lists, this tool will fix it. Restarting your laptop won't, and neither will forgetting the network and rejoining.

### The confusing part

Some services land in *both* columns, which is why this is so disorienting — part of a product works while another part is dead:

| Works | Broken | Why |
| --- | --- | --- |
| `clickup.com` (marketing site) | `app.clickup.com` (the actual app) | different infrastructure |
| `raw.githubusercontent.com` | `github.com` | the CDN has IPv6, GitHub's own servers don't |
| `chatgpt.com` | `api.openai.com` | website modernized, API not |

So "ClickUp is down" and "GitHub sort of works" are both things you might reasonably conclude. Neither is what's happening.

### Check any site yourself

The dividing line is whether a site has an IPv6 address. You can look it up for any hostname:

```bash
nslookup -type=AAAA github.com 2606:4700:4700::1111
```

```powershell
Resolve-DnsName github.com -Type AAAA -Server 2606:4700:4700::1111
```

An answer containing `has AAAA address` means the site will keep working. `can't find` or no answer means it's IPv4-only, and it will break on this kind of network.

> The lists above were measured on 2026-08-16. Companies do add IPv6 over time, so specific entries will drift — the command above is always current.

---

## What's actually going on (in plain terms)

Every website has an address, like a street address for a building. There are two kinds of address in use on the internet today:

- **IPv4** — the old kind. There aren't enough of them, so they're rationed.
- **IPv6** — the new kind. Effectively unlimited.

Think of them as **two roads** leading out of your building. Most big websites keep an address on *both* roads, so you can reach them either way.

**Here's what's broken on your network:** the IPv4 road out of the building is blocked, and the IPv6 road is open.

So websites with an address on both roads load perfectly — your computer just takes the road that works. But some large sites, GitHub and Slack among them, only ever built on the IPv4 street. With that road closed, there's no way to reach them at all. Nothing is wrong with your computer, and nothing is wrong with GitHub.

### Why the network broke this way

Usually because of how IPv4 addresses are rationed. Everyone on the network typically shares **one** public IPv4 address, and that address supports only about 64,000 simultaneous connections for *all of them combined*. A single laptop with a browser, a chat app and a few background syncs can open hundreds.

The tell-tale sign is a daily rhythm: fine early, degrading as the place fills up, occasionally working for a few seconds at a time. Hotels, cafés, conference venues, co-working spaces and busy office guest networks are the usual culprits, and some home ISPs do it too. IPv6 never has this problem, because there are enough addresses to go around and no rationing is needed.

Other versions of the same failure: the network's IPv4 uplink is simply down while IPv6 keeps working, or a firewall blocks IPv4 and was never given matching IPv6 rules. The symptom you see is identical.

You can't fix any of this yourself — it's the network operator's equipment. But you can go around it.

### How the fix works

Think of it as **mail forwarding**.

You use a forwarding office that sits on the open IPv6 road but has a door onto the closed IPv4 street.

**1. You ask "where is github.com?"** Normally your network answers with GitHub's real address, on the road you can't use. Instead, you ask a *different* directory service — one that gives you the **forwarding office's** address, with GitHub's real address written into the end of it, like a suite number.

**2. Your computer sends the request** to that address, down the road that works. It has no idea anything unusual is happening. Neither do your apps.

**3. The forwarding office reads the suite number**, sees it means "GitHub, IPv4 street," walks out its other door, and delivers your request. GitHub replies to the office, and the office passes it back to you.

The envelope stays sealed the whole way — that's the padlock icon in your browser. The office can see *who* you're writing to, but not what's inside.

**All you change is which directory service you ask.** That's a single setting on your computer, and it's exactly what this script flips. Nothing gets installed.

### What this looks like technically

The directory service is a **DNS64 resolver**, the forwarding office is a **NAT64 gateway**, and the "suite number" is the IPv4 address embedded in the last 32 bits of a synthesized IPv6 address:

```
github.com  A     20.26.156.215   ->  0x14 0x1a 0x9c 0xd7

                  2a00:1098:2b::1:141a:9cd7
                                   ^^^^^^^^^
                                   the IPv4 address, in hex
```

Your machine sends ordinary IPv6 to that address. The `/96` prefix is BGP-routed to the gateway operator, which strips it, recovers `20.26.156.215`, rewrites the packet as IPv4 from its own public address, and relays the reply back. Same mechanics as the NAT in your home router, just translating between address families.

Your traffic leaves over IPv6 and creates **zero NAT state on the broken network** — which is precisely why it keeps working when native IPv4 has collapsed.

### Only broken sites are affected

Dual-stack sites are **not** routed through the gateway. The resolver returns their real address and your traffic goes direct:

| Site | Connects to | Path |
| --- | --- | --- |
| google, cloudflare, facebook, npm | their own IPv6 address | direct |
| github, slack | `2a00:1098:*` | via gateway |

Your **DNS lookups**, however, all go to the resolver operator — including for sites you then reach directly. Traffic path and lookup path are separate things.

---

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

**Windows:** download the repo, then open PowerShell **as administrator** in that folder.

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

Resolvers: 2a00:1098:2b::1 2a01:4f8:c2c:123f::1

  github.com         ok (http 200)
  www.google.com     ok (http 200)
```

`on` and `off` prompt for `sudo`. The script detects your platform and picks the right mechanism automatically:

| Platform | Mechanism |
| --- | --- |
| macOS | `networksetup` |
| Linux + NetworkManager | `nmcli` |
| Linux + systemd-resolved | `resolvectl` |
| Other Linux | `/etc/resolv.conf` (backed up first) |

Targets are detected, not hardcoded — the macOS service name is read from the hardware port, and on Linux the interface is taken from the default route.

### Windows

```powershell
.\nat64.ps1 status
.\nat64.ps1 on
.\nat64.ps1 off
```

Run PowerShell **as administrator** for `on` and `off`. If the scripts are blocked, allow them for this session only:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

---

## Doing it manually

The script only changes your DNS servers. You can do exactly the same thing by hand in your network settings — use whichever you prefer. **Both DNS servers are IPv6 addresses; that's expected, not a typo:**

```
2a00:1098:2b::1
2a01:4f8:c2c:123f::1
```

### macOS

**System Settings** → **Network** → select **Wi-Fi** → **Details…** → **DNS** tab.

1. Click **+** under *DNS Servers* and add each address above
2. Click **OK**, then **Apply**
3. **To undo:** select each address, click **–**, then **OK** → **Apply**

Or from Terminal:

```bash
sudo networksetup -setdnsservers Wi-Fi 2a00:1098:2b::1 2a01:4f8:c2c:123f::1
sudo dscacheutil -flushcache && sudo killall -HUP mDNSResponder
```

```bash
# undo
sudo networksetup -setdnsservers Wi-Fi Empty
```

### Windows 11 / 10

**Settings** → **Network & Internet** → **Wi-Fi** → **Hardware properties** → **DNS server assignment** → **Edit**.

1. Switch the dropdown from *Automatic (DHCP)* to **Manual**
2. Turn **IPv6** on
3. *Preferred DNS*: `2a00:1098:2b::1` — *Alternate DNS*: `2a01:4f8:c2c:123f::1`
4. **Save**
5. **To undo:** set the dropdown back to **Automatic (DHCP)**

Or from an administrator PowerShell:

```powershell
Set-DnsClientServerAddress -InterfaceAlias 'Wi-Fi' -ServerAddresses '2a00:1098:2b::1','2a01:4f8:c2c:123f::1'
Clear-DnsClientCache
```

```powershell
# undo
Set-DnsClientServerAddress -InterfaceAlias 'Wi-Fi' -ResetServerAddresses
```

If IPv4-only sites still fail on Windows, DHCP-provided IPv4 DNS servers are probably answering first. Uncheck **Internet Protocol Version 4 (TCP/IPv4)** for that adapter in *Network Connections* → adapter → *Properties*, or let `nat64.ps1 on` tell you the exact command.

### Linux — GNOME / Ubuntu

**Settings** → **Wi-Fi** → gear icon next to your network → **IPv6** tab.

1. Turn **Automatic** *off* next to *DNS*
2. Enter both addresses separated by a comma
3. **Apply**, then toggle the Wi-Fi connection off and on
4. **To undo:** turn *Automatic* back on

Or from a terminal:

```bash
nmcli connection modify "<your-wifi-name>" ipv6.dns "2a00:1098:2b::1,2a01:4f8:c2c:123f::1" ipv6.ignore-auto-dns yes ipv4.ignore-auto-dns yes
nmcli connection up "<your-wifi-name>"
```

```bash
# undo
nmcli connection modify "<your-wifi-name>" ipv6.dns "" ipv6.ignore-auto-dns no ipv4.ignore-auto-dns no
nmcli connection up "<your-wifi-name>"
```

Run `nmcli connection show --active` to find your network's name.

### Linux — systemd-resolved, no NetworkManager

```bash
sudo resolvectl dns wlan0 2a00:1098:2b::1 2a01:4f8:c2c:123f::1
sudo resolvectl flush-caches
```

```bash
# undo
sudo resolvectl revert wlan0
```

---

## Checking the setting by hand

To confirm the change took effect, without trusting the script:

### macOS

**System Settings** → **Network** → **Wi-Fi** → **Details…** → **DNS**. The two addresses should be listed.

```bash
networksetup -getdnsservers Wi-Fi     # your servers, or "There aren't any DNS Servers set"
scutil --dns | grep nameserver        # what the system is actually using
```

### Windows

**Settings** → **Network & Internet** → **Wi-Fi** → **Hardware properties**. *DNS server assignment* should read **Manual**.

```powershell
Get-DnsClientServerAddress -InterfaceAlias 'Wi-Fi'
ipconfig /all      # look for "DNS Servers" under your adapter
```

### Linux

**Settings** → **Wi-Fi** → gear icon → **Details** tab shows the DNS in use.

```bash
resolvectl status                     # per-interface, "DNS Servers:"
nmcli device show | grep DNS
cat /etc/resolv.conf                  # may just point at a local stub resolver
```

### Any platform — does it actually work?

The real test is whether an IPv4-only site loads. This should print `200`:

```bash
curl -sS -m 10 -o /dev/null -w "github=%{http_code}\n" https://github.com
```

```powershell
(Invoke-WebRequest https://github.com -Method Head -UseBasicParsing).StatusCode
```

And this shows whether you're going through the gateway — an address starting `2a00:1098` or `2a01:4f8` means the forwarding is active:

```bash
curl -s -o /dev/null -w "%{remote_ip}\n" https://github.com
```

---

## Browsers that ignore your DNS setting

If **`curl` works but your browser doesn't**, the browser is using its own DNS (DNS-over-HTTPS) and never sees your setting. It looks up the real IPv4 address and hangs.

| Browser | Where to turn it off |
| --- | --- |
| Chrome | `chrome://settings/security` → **Use secure DNS** → off |
| Edge | `edge://settings/privacy` → **Use secure DNS** → off |
| Firefox | `about:preferences#privacy` → **Enable DNS over HTTPS** → off |
| Safari | nothing to change — it uses the system resolver |

Afterwards, quit the browser fully and reopen it so it drops cached failures.

---

## Limits

- **Only hostnames work.** Connecting straight to an IPv4 address (`ssh 203.0.113.5`) skips DNS entirely, so nothing can substitute the forwarding address.
- **You'll appear to be in another country.** IPv4-only servers see the gateway's address, not yours. Expect fraud checks on banking, geo-blocks on streaming, more CAPTCHAs, and failures against corporate IP allowlists. **Turn it off before banking.**
- **Extra latency.** Your packets detour via the gateway's location regardless of where the server is.
- **Apps with their own DNS** — DoH browsers, and Docker containers, which use their own resolver and usually have IPv6 disabled.
- **Apps forcing IPv4 sockets**, e.g. Java with `preferIPv4Stack=true`.
- **VPNs using IPsec/ESP or GRE.** NAT64 translates TCP, UDP and ICMP only. WireGuard and OpenVPN over UDP are fine.
- **DNSSEC validation fails client-side**, because the synthesized records are forged by design.
- **FTP active mode, SIP, some WebRTC** — they carry IPv4 addresses inside the payload and need an ALG.

Rule of thumb: fine for development work — git, package registries, docs, APIs, Slack. Switch it off for anything that cares about who and where you are.

---

## Privacy and trust

The default resolvers are the free public gateways run by [nat64.net](https://nat64.net). It's a best-effort volunteer service with no SLA, and it can disappear.

Dual-stack hosts never touch the gateway. Only IPv4-only destinations are relayed, and those stay TLS-encrypted end to end. What the operator can observe is **which** IPv4 hosts you reach and when, plus your DNS queries in the clear.

That's a reasonable trade for getting work done from a hotel. It is not a substitute for a VPN, and it's worth thinking twice before routing sensitive internal services through it.

Point `DNS64_RESOLVERS` (or `$Dns64Resolvers` on Windows) at your own gateway if you'd rather not depend on a third party.

---

## Turn it off when you leave

```bash
./nat64.sh off
```

Otherwise every IPv4-only destination keeps transiting the gateway on every network you join afterwards.

---

## License

MIT — see [LICENSE](LICENSE).
