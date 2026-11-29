# GL.iNet Opal Tailscale

Reproducible build and configuration files for running Tailscale on the GL.iNet GL-SFT1200 (Opal, Siflower MIPS).

The repository is the source of truth for build and configuration files. **Do not commit router state, node keys, auth keys, credentials, or device-specific exit-node addresses.**

## Build target

- Tailscale: `v1.104.7`
- Go: `1.27.4` (Go 1.27 or newer is required for the Opal's Linux 4.14 kernel)
- GOOS: `linux`
- GOARCH: `mipsle`
- GOMIPS: `hardfloat` (Siflower mapping)
- CGO: disabled
- Daemon build tag: `ts_include_cli`
- Linker flags: `-s -w`
- UPX: not used

The architecture mapping follows [Lanrat's upstream build script](https://github.com/lanrat/openwrt-tailscale-repo/blob/main/build.sh).

## Reproducible builds

Run in a GitHub Codespace or another Linux environment with Go 1.27+ and Git:

```bash
bash build-opal.sh
bash build-helper.sh
```

The outputs are written to:

- `dist/tailscaled-opal-mipsle-hardfloat`
- `dist/set-exit-node-opal-mipsle-hardfloat`

GitHub Actions builds both binaries on pushes affecting the build/configuration files and on manual workflow dispatch. The binaries are uploaded together as a seven-day workflow artifact; they are not committed to Git.

## Router files

- `files/tailscale.init`: tested procd service definition.
- `files/firewall.user.snippet`: persistent NAT rule required for LAN clients routed through the exit node.
- `set-exit-node.go`: one-time helper for selecting an exit node through the local Tailscale daemon API.

### Install the daemon and procd service

The tested Opal service runs the daemon with:

```sh
/overlay/tailscaled --state=/overlay/tailscaled.state --socket=/tmp/tailscaled.sock
```

Install the daemon at `/overlay/tailscaled`, then install the service file as `/etc/init.d/tailscale`. Enable it at boot and start it:

```sh
chmod 755 /etc/init.d/tailscale
/etc/init.d/tailscale enable
/etc/init.d/tailscale start
```

The service uses procd supervision and respawn. Standard output and errors are sent to the system log.

**Preserve `/overlay/tailscaled.state` when updating the daemon.** It contains the router's persistent Tailscale identity and preferences. Never upload or commit it.

### Configure the exit node

Build the helper and copy it to the router. Run it once with the Tailscale IP of the desired exit node:

```sh
/overlay/set-exit-node <exit-node-tailscale-ip>
```

For example, substitute the actual exit-node IP assigned in your own tailnet. The helper enables LAN access while selecting that exit node. This is a configuration action, not a boot-time service; Tailscale persists the preference in its state.

### Route LAN clients through the exit node

Append the contents of `files/firewall.user.snippet` to `/etc/firewall.user`. The rule masquerades traffic leaving through `tailscale0`, allowing LAN clients to use the router's Tailscale exit-node route.

### Verify

Useful checks on the router:

```sh
ubus call service list '{"name":"tailscale"}'
ip addr show tailscale0
ip route show table 52
ip route get 1.1.1.1
iptables -t nat -C POSTROUTING -o tailscale0 -j MASQUERADE
```

Confirm the procd instance is running, `tailscale0` is up, the Tailscale routing table has its default route, and the NAT rule exists. Test internet access from a LAN client as well.

## Recovery and safety

- Keep a backup of the working daemon before replacing it.
- Do not overwrite or delete `/overlay/tailscaled.state` during a binary update.
- Do not disable the working service until a replacement binary has been copied and checked.
- Test reboot/autostart only when local access to the router is available in case remote connectivity does not return.
- Keep private router state and tailnet credentials out of this repository.
