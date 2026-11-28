# GL.iNet Opal Tailscale build

This repository builds an **uncompressed** Tailscale combined CLI/daemon executable for the GL.iNet GL-SFT1200 (Opal), following the Opal community guide's manual build command and Lanrat's MIPS Siflower architecture mapping.

## Build target

- Tailscale: `v1.104.7` (same release as the package currently installed on the Opal)
- Go: `1.27+` (Go 1.27.3 is available in the Codespace)
- GOOS: `linux`
- GOARCH: `mipsle`
- GOMIPS: `hardfloat` (the upstream `mips_siflower` mapping)
- CGO: disabled (static-compatible build)
- Build tag: `ts_include_cli`
- Linker flags: `-s -w`
- UPX: deliberately not used

The build flags and architecture mapping follow [Lanrat's upstream build script](https://github.com/lanrat/openwrt-tailscale-repo/blob/main/build.sh). The Go 1.27 minimum addresses the 32-bit Linux runtime syscall incompatibility affecting the Opal's Linux 4.14 kernel.

## Build

Open this repository in its Codespace and run:

```bash
bash build-opal.sh
```

The output is written to:

```
dist/tailscaled-opal-mipsle-hardfloat
```

The script prints Go build metadata, binary size, and a SHA-256 checksum. The output binary is not committed to Git.

**Important:** Building does not install or start Tailscale on the router. Keep the router's existing Tailscale service disabled until the replacement has been checked and tested. Do not overwrite the installed package or binary yet.
