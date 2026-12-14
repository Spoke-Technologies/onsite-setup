# Onsite setup reference

[New Pi setup](README.md) · [Samba](#add-samba-to-an-already-deployed-pi) · [Routes](#add-a-persistent-route) · [Logs](#logs-and-retries)

## Deployment requirements

- A sudo-enabled user and outbound access to AWS, Hub and the venue's upstream system.
- AWS SSO access to the account hosting `com.spokehub.OnsiteAgent` in `ap-southeast-2`.
  The role needs [Greengrass provisioning permissions](https://docs.aws.amazon.com/greengrass/v2/developerguide/provision-minimal-iam-policy.html),
  plus permission to describe IoT things, list/describe components, create deployments
  and list effective deployments.
- A published agent release and artifact-bucket access for `GreengrassV2TokenExchangeRole`.
- A configured Hub member source. The wizard tells you when to click **Bootstrap Agent**
  and paste the client ID and single-line private key.

[spoke-hub](https://github.com/Spoke-Technologies/spoke-hub) contains the agent code.
The installer sets up Java, Node.js 24 LTS, AWS CLI and Greengrass, which starts
on boot. It keeps existing system Node.js versions of 24.8 or newer.
ML-DSA-44 and ML-DSA-87 credentials require agent 0.4.0 or newer. Older agents
can use Ed25519.

The wizard saves non-secret answers in `~/.config/spoke-onsite/setup.env` and
sends the private key to the device’s Greengrass configuration. It removes the
temporary deployment file on exit. AWS CLI keeps its normal SSO cache.

## FBI share settings

| Setting | Default |
| --- | --- |
| Folder | `/srv/samba/fbi` |
| Linux group | `fbi` |
| Local database | `/var/lib/spoke-onsite/max-fbi-agent.sqlite` |
| Windows share | `fbi` |
| Samba login | `FBI` |

The Windows share name can differ from the folder name. Use 1–80 letters, digits,
underscores or hyphens, starting with a letter or digit. Reserved names and names
used by unrelated shares are unavailable. The wizard never saves the password in
the answers file.

Setup backs up `smb.conf`, preserves unrelated shares, enables SMBv1 (`NT1`) and NTLM,
and leaves the firewall unchanged. It adds the Samba login, `ggc_user` and the Pi
login to the selected group. The Samba login and group own the share tree.
Directories use `2770` and files use `0660`. New Samba files keep group read/write
access. Reconnect SSH to pick up the new group membership.

## Rotate an existing onsite client's signing key

Run this as the original setup user on a Pi with agent **0.4.0 or newer**.
Upgrade older agents in Hub first so rotation can preserve the checkpoint
encryption secret. ML-DSA keys also require Node.js 24.8+.

```bash
curl -fsSL https://raw.githubusercontent.com/Spoke-Technologies/onsite-setup/main/install.sh -o onsite-setup.sh && bash onsite-setup.sh --update-client-key
```

The command uses the saved IoT thing name and the `spoke-onsite-setup` AWS profile
(or `AWS_PROFILE` if set). The role must be able to describe the thing and to
list, read and revise its device-specific Greengrass deployment.

1. Check the device, Hub URL and client ID.
2. In **Hub → Access Keys**, rotate that client with a grace period. Paste the new private key at the hidden prompt.
3. Match the displayed public key fingerprint to the new key in Hub before pressing Enter to apply it.
4. After deployment, check **Last used** in Hub. Wait for a signed request with the new key before retiring the old one.

## Add Samba to an already-deployed Pi

Keep the agent’s folder and database paths. Follow the [FBI prompts](README.md#fbi-prompts)
to configure the share, group access and optional route without redeploying the agent.
To rename the managed share, enter the new Windows share name and reconnect
Windows and MAX using that name. Enter keeps the saved name on subsequent runs.

```bash
curl -fsSL https://raw.githubusercontent.com/Spoke-Technologies/onsite-setup/main/install.sh -o onsite-setup.sh && bash onsite-setup.sh --fbi-share-only
```

## Add a persistent route

For example, a venue might supply this Windows command.

```text
route add -p 10.128.26.0 mask 255.255.255.0 192.168.0.254
```

| FBI prompt | Entry for this example |
| --- | --- |
| Destination network | `10.128.26.0` |
| Subnet mask or prefix length | `255.255.255.0` or `24` |
| Gateway IP | `192.168.0.254` |
| Network interface | Press Enter for `eth0` on Ethernet, or type the connected interface that can reach the gateway. |

The standalone command takes all four values explicitly. Replace the example
values with the venue’s network, mask, gateway and interface.

```bash
curl -fsSL https://raw.githubusercontent.com/Spoke-Technologies/onsite-setup/main/install.sh -o onsite-setup.sh && bash onsite-setup.sh --route-add 10.128.26.0 255.255.255.0 192.168.0.254 eth0
```

The command needs Python 3, [NetworkManager](https://networkmanager.dev/docs/api/latest/nmcli.html)
and sudo. It adds the route to the active connection alongside existing routes
and reapplies the profile without disconnecting. The route persists across
reboots. You can repeat the command without creating duplicates. If reapplying
fails after saving, fix the reported error and rerun it.

Check the interface and route using the venue’s actual server IP in the last command.

```bash
nmcli device status
ip -4 address show dev eth0
ip -4 route show 10.128.26.0/24
ip -4 route get 10.128.26.1
```

For this example, look for `via 192.168.0.254 dev eth0`. Check server availability
and firewall access separately.

## Map a hostname to a local IP when DNS is unavailable

Use an IPv4 address and a hostname without a URL scheme, port or path.
This example points `csc-apigateway.ody.cloud` at `192.168.5.140` on this Pi.

```bash
curl -fsSL https://raw.githubusercontent.com/Spoke-Technologies/onsite-setup/main/install.sh -o onsite-setup.sh && bash onsite-setup.sh --host-map 192.168.5.140 csc-apigateway.ody.cloud
```

The command uses Python 3 and sudo to back up `/etc/hosts` and replace entries
for that exact hostname, including IPv6 entries. It preserves other names,
aliases and comments. If the Debian cloud-init header is present, it also
backs up and updates `/etc/cloud/templates/hosts.debian.tmpl` for the next boot.

Keep using the HTTPS hostname and a trusted certificate valid for that name.
Restart applications that cached the old address. Once DNS works, remove the
override with `sudoedit /etc/hosts` and remove it from the template if updated.

Check the resolver and HTTPS connection on the Pi.

```bash
getent ahostsv4 csc-apigateway.ody.cloud
curl -I --connect-timeout 10 https://csc-apigateway.ody.cloud
```

## Fetch the Ethernet MAC address

Run this on the Pi to display its `eth0` MAC address, for example for venue network
registration. It works before or after deployment, without sudo, AWS sign-in or
any setup changes. The Ethernet cable does not need to be connected.

```bash
curl -fsSL https://raw.githubusercontent.com/Spoke-Technologies/onsite-setup/main/install.sh -o onsite-setup.sh && bash onsite-setup.sh --eth-mac
```

The output is `Ethernet MAC (eth0): <mac-address>`. A missing interface or invalid
address reports an error and exits unsuccessfully.

## Set up Tailscale remote access

Your tailnet must [define `tag:restricted` and its owners](https://tailscale.com/docs/features/tags).
Sign in with an account allowed to assign it. Configure grants or ACLs to restrict
access. Tagging changes a user-owned device to a tagged server identity.

```bash
curl -fsSL https://raw.githubusercontent.com/Spoke-Technologies/onsite-setup/main/install.sh -o onsite-setup.sh && bash onsite-setup.sh --tailscale-only
```

Run as a sudo-enabled Pi user. The [official installer](https://tailscale.com/docs/install/linux)
sets up Tailscale, and the wizard enables `tailscaled` at boot. Open the printed
link on your laptop, sign in and approve the Pi in the admin console if required.
Rerun if approval takes longer than five minutes. Setup verifies the tag and
prints the Tailscale IPv4 address.

Already connected devices with this tag keep their session. If Tailscale requests
existing flags, follow its printed command and rerun the wizard. Access uses
existing services such as SSH. Tailscale SSH, subnet routing and exit-node
routing stay unchanged.

## Logs and retries

The installer stops if Greengrass already exists or the AWS device name is taken.
After a partial failure, inspect the Pi and AWS device before retrying. Use either
command to follow the relevant log.

```bash
sudo tail -n 100 -f /greengrass/v2/logs/greengrass.log
sudo tail -n 100 -f /greengrass/v2/logs/com.spokehub.OnsiteAgent.log
```

## Development checks

Run `bash test.sh` with Bash, Node.js 24.8+, Python 3, jq and AWS CLI 2.37.4+.
The SSO check uses a temporary config without signing in or making AWS requests.

Run the Samba integration check in a disposable container.

```bash
docker run --rm -v "$PWD:/src:ro" debian:trixie-slim bash -c 'apt-get update -qq && apt-get install -y -qq --no-install-recommends samba smbclient python3 sudo && bash /src/test-samba.sh'
```

The container checks SMBv1 authentication and filesystem permissions. It stubs
service and route commands. Verify live NetworkManager routing on a Pi.
