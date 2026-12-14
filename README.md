# Spoke onsite setup

Use a **new Raspberry Pi with Raspberry Pi OS Lite (64-bit)**. Connect it to the
venue network and SSH in as a user with sudo access. Have your AWS sign-in and
the venue’s Hub member source ready. [Check deployment requirements](REFERENCE.md#deployment-requirements).

**Odyssey setup** — If the Pi can’t resolve the Odyssey API hostname, follow
[Map a hostname](REFERENCE.md#map-a-hostname-to-a-local-ip-when-dns-is-unavailable)
using the venue’s hostname and local IP address before running the installer.

```bash
curl -fsSL https://raw.githubusercontent.com/Spoke-Technologies/onsite-setup/main/install.sh -o onsite-setup.sh && bash onsite-setup.sh
```

## What to enter

**Enter accepts the value in brackets.** At `[Y/n]`, Enter means **Yes**.
Type `n` to stop. On reruns, check the displayed values because the wizard remembers previous answers.

1. **Device name** — Enter a unique name such as `spoke-venue-pi-01`.
2. **AWS sign-in** — Press Enter for the SSO defaults. Open the link on your laptop,
   approve the code and select the account and role for the onsite agent.
   Check the account and device name. Press Enter for the latest agent version.
3. **Deployment mode** — Press Enter for `iot`, or type `fbi` for MAX file exports
   and complete the [FBI prompts](#fbi-prompts).
4. **Hub credentials** — Press Enter for the standard Hub API URL.
   In Hub, open the venue’s member source and click **Bootstrap Agent**.
   Paste the **client ID** and **single-line private key** at their prompts.
   The key stays hidden as you paste.
5. **Deploy** — Check the device, account, version and mode, then press Enter.
   Once deployment finishes, check for a recent heartbeat in Hub and request a
   sync, or verify a MAX export for FBI.

## FBI prompts

Use a **MAX Gaming** member source with **FBI live transport** in Hub.

| Prompt | What to enter |
| --- | --- |
| Folder, group and local database | Press Enter at each prompt to keep the Pi defaults. |
| Windows share name and Samba username | Press Enter for `fbi` and `FBI`, or type the venue’s values. |
| Samba password | Enter it twice. Both entries are hidden. |
| Destination network | Enter the network after `route add -p`. For no route, accept `[skip]` or type `skip` if a network is saved. |
| Mask and gateway | Enter the mask after `mask` (Enter for `255.255.255.0`), then the last IP in the command. |
| Network interface | Press Enter for Ethernet (`eth0`), or type another connected interface such as `wlan0`. |

FBI setup enables SMBv1 and NTLM. From Windows, connect to `\\<Pi-IP>\fbi` with
the Samba login, substituting your chosen share name if needed. Configure MAX
to write `FBI.csv` and `FBI.sem` there. [See a route example](REFERENCE.md#add-a-persistent-route).

## Other tasks

- [Add or rename an FBI share](REFERENCE.md#add-samba-to-an-already-deployed-pi) · [Rotate a signing key](REFERENCE.md#rotate-an-existing-onsite-clients-signing-key)
- [Add a route](REFERENCE.md#add-a-persistent-route) · [Map a hostname](REFERENCE.md#map-a-hostname-to-a-local-ip-when-dns-is-unavailable) · [Get the Ethernet MAC](REFERENCE.md#fetch-the-ethernet-mac-address)
- [Set up Tailscale](REFERENCE.md#set-up-tailscale-remote-access) · [Check logs and retries](REFERENCE.md#logs-and-retries) · [Run tests](REFERENCE.md#development-checks)
