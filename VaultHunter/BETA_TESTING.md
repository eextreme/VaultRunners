# Vault Hunter co-op beta: setup guide

Vault Hunter co-op runs over **ZeroTier**, a free virtual network. It makes your PCs behave as if they were on the same LAN, so nobody has to open ports on their router. One player **hosts** and the others **join** by the host's ZeroTier IP address.

Expect about 15 minutes for the first setup. After that, joining a session takes a few seconds.

---

## For the organizer (do this once)

1. Create a free account at **https://my.zerotier.com** (ZeroTier Central).
2. Click **Create A Network**. Copy the 16-character **Network ID**, for example `8056c2e21c000001`.
3. Open the network's settings and check these:
   - **Access Control: Private.** This is the default and is recommended: you approve each tester yourself.
   - **IPv4 Auto-Assign: on.** Pick any range, such as `10.147.17.*`.
   - **Enable Broadcast: on.** This is the default. It lets "Search the network" in the game find hosts.
4. Send each tester the Network ID. They download the game itself over ZeroTier (step 6).
5. When testers join, they show up under **Members** on the network page. Tick **Auth** next to each one. Give them a name in the "Name" box so you can tell who is who.
6. **Share the game over ZeroTier.** Run this in a terminal in the project folder:
   ```
   python tools/serve_beta.py --godot "C:/path/to/Godot4.7.exe"   # prints: Testers open http://<your ZeroTier IP>:24580
   ```
   - Send testers the address it prints. Leave the terminal open for as long as you want the download page up. Press Ctrl+C to stop it.
   - **It keeps the build up to date by itself.** It watches the `VaultHunter/` folder. About a minute after you stop changing files, it exports a new build in the background. The page then offers the new zip, named with its date and commit, such as `VaultHunter-beta-20261219-221530-cb0ed41.zip`. Until the new zip is finished, testers still get the previous one. The last 3 builds are kept in `build/releases/`.
   - After an update, tell testers to download again. Everyone in a session needs the same build.
   - Instead of `--godot`, you can set the `GODOT` environment variable. To share the existing build without rebuilding, add `--no-rebuild`. To make a build by hand, run `python tools/build_beta.py`.
   - The first time, Windows Firewall asks about Python. Allow it on **Public** networks too, because Windows often treats ZeroTier as Public.
   - The server only listens on your ZeroTier address and only shares the build zips and this guide. Nobody outside the ZeroTier network can reach it.

The free ZeroTier plan covers a small group (about 10 devices on 1 network at the time of writing). See zerotier.com/pricing for the current limits.

---

## For every tester

### 1. Install ZeroTier and join the network
1. Download and install **ZeroTier One** from **https://www.zerotier.com/download/**.
2. Click the ZeroTier icon in the system tray (bottom right, near the clock). Choose **Join New Network...**, paste the Network ID, and click **Join**.
3. If Windows asks *"Do you want to allow your PC to be discoverable by other PCs on this network?"*, click **Yes**.
4. Tell the organizer you have joined, and wait for them to tick **Auth** for you.
5. Click the tray icon again and open **Show Networks**. Your network should say **OK** and list an IP such as `10.147.17.23`. That is your **ZeroTier IP**.

| Status in ZeroTier | Meaning |
|---|---|
| `REQUESTING_CONFIGURATION` or `ACCESS_DENIED` | The organizer has not authorized you yet |
| `OK` | You are on the network |

### 2. Download, unzip and run the game
- Once you are authorized (status **OK**), open the address the organizer sent, such as `http://10.147.20.223:24580`, in your browser. Click **VaultHunter-beta.zip**.
- If the page doesn't load, check that ZeroTier shows **OK** and that the organizer has the download server running.
- Unzip `VaultHunter-beta.zip` anywhere and run `VaultHunter.exe`.
- Windows SmartScreen may warn that the app is unrecognized, because beta builds are unsigned. Click **More info**, then **Run anyway**.

### 3. Hosting a session
1. On the title screen, click **Co-op (ZeroTier / LAN)**.
2. Type your name and click **Host a session**.
3. The first time, **Windows Firewall** asks whether to allow Vault Hunter. Tick **both Private and Public**, then click **Allow**. ZeroTier networks are often treated as "Public" by Windows, so ticking only Private will block your friends.
4. The window shows **Your ZeroTier IP (share this)**. Send that IP to the others. The game uses UDP port **24565**, plus **24566** for network search.

You can also host or join from the in-game **Esc** menu. Your current game carries on.

### 4. Joining a session
1. On the title screen, click **Co-op (ZeroTier / LAN)** and type your name.
2. Join the host in one of two ways:
   - Type the host's ZeroTier IP and click **Join**.
   - Click **Search the network** and double-click the host in the list.
3. Leave **Bring my saved hunter** ticked to play your own character. Untick it to start a fresh one.

The game remembers your name and the last IP you joined.

---

## Playing together

- **Your hunter, your save.** Each player keeps their own character, pack, skills and save file. Saving works as usual (in the Vale, F5 or autosave).
- **Shared creatures.** Everyone in the same place sees and fights the same creatures. When one dies, **everyone there** gets the XP, quest and contract credit, and their **own loot roll**. Loot, crates, chests and gathering nodes are separate for each player, so nobody steals anyone's drops.
- **Vaults as a party.** One player opens a vault with their Keystone. The others go to the Gate Circle, press **F** on the gate, and pick **⚑ Join \<name\> · \<vault\>** at the top of the list. Joining costs no Keystone. Everyone present when the guardian falls gets the clear and the trophy chest.
- **The Deeps.** Players at the same depth share the same cave.
- **No pause.** In co-op the world keeps running while a menu is open. Your hunter just stands still, so find a safe spot before you craft.
- **Chat.** Press **Enter** to chat, Enter to send, Esc to cancel. The party list (top left) shows each player's health and where they are. Friends also show as blue dots on the minimap.
- **Time of day** follows the host.
- **If the host quits,** everyone else carries on solo in whatever map they are in. Nothing is lost.

---

## Troubleshooting

| Problem | Try this |
|---|---|
| "Could not reach the host" | Check that both of you show **OK** in ZeroTier, and that the IP is the host's *ZeroTier* IP (not their home Wi-Fi IP). Then ask the host to check their firewall (see below). |
| Search finds nothing | Search uses broadcast. Make sure "Enable Broadcast" is on for the network, or just type the IP. |
| "Version mismatch" | You and the host have different builds. Everyone needs the same zip. |
| It connects, but lag is high | In ZeroTier, open **Show Networks** and look at the peer path. `RELAY` means a direct connection could not be made, which often happens behind strict routers or mobile hotspots. A wired connection or another network usually helps. |
| The firewall prompt was dismissed or answered wrong | See the firewall fix below. |

To check the connection, open a terminal and run `ping <host's ZeroTier IP>`. If ping times out but ZeroTier shows OK, Windows on the host is probably blocking traffic.

**Firewall fix.** The host runs these in an **administrator** PowerShell. The first command opens the game ports. The second marks the ZeroTier network as Private.

```powershell
New-NetFirewallRule -DisplayName "Vault Hunter co-op" -Direction Inbound -Protocol UDP -LocalPort 24565-24566 -Action Allow
Get-NetConnectionProfile | Where-Object InterfaceAlias -like "ZeroTier*" | Set-NetConnectionProfile -NetworkCategory Private
```

---

## Known beta limitations (please report anything else)

- Creatures do not get tougher with more players yet. Groups will find vaults easier.
- You see other players' arrows, bolts, spell shots and melee swings. You do **not** yet see their ground effects (Fire Wall, Quake, infusion blasts), although those still do damage.
- Pull and carry effects (Maelstrom, Cyclone) only move creatures for the player who runs that area. That is whoever arrived there first.
- Each player's fox, Sorrel, is visible only to that player.
- Up to 8 players per session.

### What to report
Please include:
- what you were doing
- who was hosting
- roughly when it happened

The game log is in `%APPDATA%\Godot\app_userdata\Vault Hunter- Ashgrove Vale\logs\`. Attach the latest `godot.log` from both the host and the player who had the problem.
