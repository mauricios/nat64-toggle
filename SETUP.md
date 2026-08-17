# Simple setup guide

**No technical knowledge needed.** Follow the steps for your device. It takes about two minutes, changes one setting, and is easy to undo.

If you'd rather understand what's going on first, the [main README](README.md) explains it — but you don't need to read it to make this work.

---

## Step 1 — Is this the right fix for you?

Answer these two questions:

1. Do **some** websites load normally? (Google, YouTube, Facebook)
2. Do **other** websites hang forever and then time out? (GitHub, Slack, X/Twitter, Reddit)

**If yes to both — this guide will fix it.**

If *nothing* loads at all, this isn't your problem. You have a normal connection failure: check your Wi-Fi, or restart your router.

---

## Step 2 — Copy these two addresses

You'll paste these into your settings in a moment. They look strange because they're the new style of internet address, with letters and colons — that's correct, don't worry about it.

```
2001:67c:2960::64
```

```
2a00:1098:2b::1
```

> ⚠️ Copy them **exactly**, including every colon. One wrong character and it won't work.

---

## Step 3 — Change the setting on your device

Jump to your device:

- [Windows 11](#windows-11)
- [Windows 10](#windows-10)
- [Mac](#mac)
- [iPhone or iPad](#iphone-or-ipad)
- [Android phone](#android-phone)
- [Ubuntu / Linux](#ubuntu--linux)

---

### Windows 11

1. Click the **Start** button, then **Settings** (the gear icon)
2. Click **Network & internet** in the left sidebar
3. Click **Wi-Fi**
4. Click **Hardware properties**
5. Find **DNS server assignment** and click the **Edit** button next to it
6. Change the dropdown from **Automatic (DHCP)** to **Manual**
7. Turn the **IPv6** switch **on**
8. In **Preferred DNS**, paste: `2001:67c:2960::64`
9. In **Alternate DNS**, paste: `2a00:1098:2b::1`
10. Click **Save**

**To undo later:** same steps, but at step 6 change the dropdown back to **Automatic (DHCP)** and click Save.

---

### Windows 10

1. Click **Start**, then **Settings** (the gear icon)
2. Click **Network & Internet**
3. Click **Wi-Fi** in the left sidebar, then click the name of the network you're connected to
4. Scroll down to **IP settings** and click **Edit**
5. Change the dropdown from **Automatic (DHCP)** to **Manual**
6. Turn the **IPv6** switch **on**
7. In **Preferred DNS**, paste: `2001:67c:2960::64`
8. In **Alternate DNS**, paste: `2a00:1098:2b::1`
9. Click **Save**

**To undo later:** same steps, but at step 5 change the dropdown back to **Automatic (DHCP)**.

---

### Mac

1. Click the **Apple menu** () in the top-left corner, then **System Settings**
2. Click **Network** in the left sidebar
3. Click **Wi-Fi**
4. Click the **Details…** button next to your connected network
5. Click **DNS** in the left sidebar of the window that opens
6. Under **DNS Servers**, click the small **+** button
7. Paste `2001:67c:2960::64` and press **Enter**
8. Click **+** again, paste `2a00:1098:2b::1` and press **Enter**
9. Click **OK**

> On older Macs the menu is called **System Preferences** instead of System Settings, and you click **Advanced…** instead of **Details…**. Everything else is the same.

**To undo later:** same steps, but at step 6 click each address and press the **–** button to remove it, then click OK.

---

### iPhone or iPad

1. Open **Settings**
2. Tap **Wi-Fi**
3. Tap the small blue **ⓘ** icon next to the network you're connected to
4. Scroll down and tap **Configure DNS**
5. Tap **Manual**
6. Tap the red **–** next to any existing servers, then tap **Delete**
7. Tap **Add Server** and type `2001:67c:2960::64`
8. Tap **Add Server** again and type `2a00:1098:2b::1`
9. Tap **Save** in the top-right corner

**To undo later:** same steps, but at step 5 tap **Automatic**, then Save.

---

### Android phone

Android works a little differently — the setting applies to **all** networks, not just this Wi-Fi.

1. Open **Settings**
2. Tap **Network & internet** (on some phones: **Connections**)
3. Tap **Private DNS**
4. Choose **Private DNS provider hostname**
5. Type exactly: `dot.nat64.dk`
6. Tap **Save**

**To undo later:** same steps, but at step 4 choose **Off** or **Automatic**.

> ⚠️ Because this applies everywhere, remember to turn it off when you leave this network — otherwise it stays on at home and on mobile data too.

---

### Ubuntu / Linux

1. Click the network icon in the top-right corner, then **Settings**
2. Click **Wi-Fi** in the left sidebar
3. Click the **gear icon** ⚙ next to your connected network
4. Click the **IPv6** tab
5. Next to **DNS**, turn the **Automatic** switch **off**
6. In the box below, type both addresses separated by a comma:
   `2001:67c:2960::64,2a00:1098:2b::1`
7. Click **Apply**
8. Turn Wi-Fi off and back on again

**To undo later:** same steps, but at step 5 turn **Automatic** back **on**.

---

## Step 4 — Fix your browser (Chrome, Edge and Firefox only)

Some browsers ignore the setting you just changed. If you use **Chrome**, **Edge** or **Firefox**, do this too. **Safari users can skip this step.**

**Chrome:**
1. Copy this and paste it into the address bar, then press Enter: `chrome://settings/security`
2. Scroll down to **Use secure DNS**
3. Turn the switch **off**
4. Close Chrome completely and open it again

**Edge:** same, but paste `edge://settings/privacy` and look for **Use secure DNS**.

**Firefox:** paste `about:preferences#privacy`, scroll to the bottom, find **DNS over HTTPS**, and choose **Off**.

---

## Step 5 — Check that it worked

Open the website that wasn't loading before — GitHub, Slack, X, whichever it was.

**It loads?** You're done. Skip to [Step 6](#step-6--undo-it-when-you-leave).

**Still not loading?** Work through these in order:

| Problem | Try this |
| --- | --- |
| Nothing changed at all | Turn Wi-Fi off and on again, then reload the page |
| Works in Safari but not Chrome | You skipped [Step 4](#step-4--fix-your-browser-chrome-edge-and-firefox-only) — go back and do it |
| Still nothing | Double-check the addresses for typos, especially the colons |
| Still nothing | Restart your device and try the page again |
| Still nothing | This may not be the problem you have. See the [main README](README.md) |

---

## Step 6 — Undo it when you leave

**Important:** when you leave this Wi-Fi network, put the setting back.

Each section above ends with a **"To undo later"** line — follow it for your device. It takes 30 seconds.

If you forget, some websites may misbehave on your next network. Banking sites in particular may think you're in another country and ask you to verify your identity, so it's worth undoing before you use one.

---

## Common questions

**Is this safe?**
Your passwords, messages and banking details stay encrypted — this doesn't change that. What it does change is the route some traffic takes to reach certain websites. The service passing it along is run by volunteers and can see *which* sites you visit, but not what you do on them.

**Will it slow down my internet?**
Only slightly, and only for the websites that were broken anyway. Everything already working stays exactly as fast.

**Do I need to install anything?**
No. You're changing one setting your device already has.

**Will it cost anything?**
No. The service is free.

**Should I leave it on all the time?**
No. Turn it off when you leave this network — see [Step 6](#step-6--undo-it-when-you-leave).

**Something looks different from these steps.**
Menus move between versions. Look for the words **DNS**, **DNS server**, or **Private DNS** in your network settings — that's the setting you want, whatever the path to it looks like.

**Can I break something doing this?**
No. It's a single setting, and undoing it restores exactly what you had. It doesn't touch your files, your accounts, or anything else on your device.
