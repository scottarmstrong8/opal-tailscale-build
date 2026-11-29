# GL.iNet Opal Tailscale

Reproducible build and one-command deployment for the GL.iNet GL-SFT1200 (Opal, Siflower MIPS).

The repository is the source of truth for build and configuration files. **Never commit router state, node keys, auth keys, credentials, or device-specific exit-node addresses.**

## One-command install

After the first GitHub Release has been published, connect to the Opal by SSH and run:

```sh
wget -qO- https://raw.githubusercontent.com/scottarmstrong8/opal-tailscale-build/main/install-opal.sh | sh -s -- --exit-node 100.x.y.z
```

Replace `100.x.y.z` with the Tailscale IP of your own exit node (for example, your Flint 2). This command downloads the installer from this repository; the installer downloads the binaries and configuration files from the latest published GitHub Release.

The installer:
- Validates the supplied IPv4 exit-node address.
- Downloads the daemon, helper, procd service, and firewall snippet.
- Verifies SHA-256 checksums before making changes.
- Backs up existing daemon/helper/service/firewall files under `/overlay/backups/`.
- Preserves `/overlay/tailscaled.state` and the router's existing Tailscale identity.
- Installs/enables the procd service and installs the exit-node preference.
- Adds the LAN masquerade rule once and applies it immediately.
- Prints basic service, interface, route, and firewall verification.

Run it as root on the Opal. It is designed to be safe to run again for updates. Keep local access available during initial testing: restarting the Tailscale service can briefly interrupt remote connectivity.

## Publishing a release

Create and push a version tag after reviewing the changes:

```sh
git tag v1.0.0
git push origin v1.0.0
```

The tag-triggered GitHub Actions workflow builds both MIPS binaries, prepares the configuration assets and checksums, and publishes them as GitHub Release assets. The installer uses the latest published release.

## Reproducible local builds

Requires Linux, Git, and Go 1.27 or newer:

```sh
bash build-opal.sh
bash build-helper.sh
```

Build target:
- Tailscale: `v1.104.7`
- GOOS: `linux`
- GOARCH: `mipsle`
- GOMIPS: `hardfloat`
- CGO disabled; UPX not used
- Daemon build tag: `ts_include_cli`

## Repository files

- `build-opal.sh`: builds the Tailscale daemon.
- `build-helper.sh` and `set-exit-node.go`: build the configurable exit-node helper.
- `files/tailscale.init`: tested procd service.
- `files/firewall.user.snippet`: persistent LAN-to-exit-node NAT rule.
- `install-opal.sh`: one-command router installer.
- `.github/workflows/build-opal.yml`: short-lived build artifacts on main updates.
- `.github/workflows/release-opal.yml`: versioned release assets for the installer.

## Safety and recovery

- The installer backs up files it replaces under `/overlay/backups/`.
- It never overwrites or deletes `/overlay/tailscaled.state`.
- Keep a local recovery path available while testing a service restart.
- Do not publish router state, auth keys, node keys, or personal exit-node IPs.
