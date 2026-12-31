# Futrou Serverlet Image

Ubuntu 26.04 container images for workloads managed by Futrou Serverlets.

| Image | Contents | `amd64` only | `arm64` only |
| --- | --- | --- | --- |
| `ghcr.io/futrou/serverlet:26.04` | Ubuntu with systemd, language runtimes and their version managers, Futrou CLI | `:26.04-amd64` | `:26.04-arm64` |
| `ghcr.io/futrou/serverlet:26.04-desktop` | The image above plus an Xfce desktop and Firefox | `:26.04-desktop-amd64` | `:26.04-desktop-arm64` |

Both images in the first column are published for `linux/amd64` and `linux/arm64`, and Docker picks the right one. `26.04`, `latest` and their `-desktop` forms follow the newest patch release (publishing an older version does not move them back), so pin `26.04` to stay on it and still get fixes; a full version such as `26.04.0` stays on its release. The tags of a single architecture follow the same rules, as in `latest-desktop-arm64`.

```sh
docker pull ghcr.io/futrou/serverlet:26.04
docker pull ghcr.io/futrou/serverlet:26.04-desktop
docker pull futrou/serverlet:26.04          # the same images on Docker Hub
```

## Docker

Docker with Buildx and Compose is installed, and `serverlet` may use it without `sudo`. Its service starts only where it has `CAP_NET_ADMIN`, so elsewhere the machine boots without it. It needs a privileged container and volumes for its storage:

```sh
docker run -d --privileged --tmpfs /run --tmpfs /run/lock \
    -v /var/lib/docker -v /var/lib/containerd ghcr.io/futrou/serverlet:26.04
```

Docker does not work on Nasua yet.

## Language runtimes

| Language | Versions in the image | Manager | Also installed as |
| --- | --- | --- | --- |
| Node.js | 26 (default), 24 | `node-vm` | `nvm` |
| Bun | 1.4 (default), 1.3 | `bun-vm` | `bvm` |
| Ruby | 4 (default), 3 | `ruby-vm` | `rbenv` |
| Go | 1.27 | `go-vm` | `gvm` |
| Python | 3 | `python-vm` | `pvm` |

Each build installs the newest release that matches the version. The managers are Futrou's own Bash scripts with the commands of the tools whose names they also carry. They are not those tools, so only the commands listed by `<manager> help` work.

```sh
nvm install 22       # the newest 22.x, and use it
nvm use 26           # for yourself
nvm global 24        # for all users
rbenv global 3
```

`global` sets the version for all users. `use` sets it only for you, and comes before the global one; `use global` goes back. `rbenv local` still sets it per folder. A user's own version applies in Bash shells and what they start; services and other processes get the global one. The `serverlet` user can install more versions without `sudo`. Ruby and Python are compiled from source, so their first install also adds the build tools with `sudo`, which takes several minutes.

Downloads use HTTPS only and are verified before they are installed:

| Runtime | Verified with |
| --- | --- |
| Node.js, Bun, Go | The project's signature |
| Python | The release's Sigstore bundle |
| Ruby | SHA-256 from ruby-lang.org, which publishes no signatures |

## Running the images

systemd needs `/run` and `/run/lock` as tmpfs and a writable cgroup. It does not need a privileged container:

```sh
docker run -d --cgroupns=private --security-opt writable-cgroups=true \
    --tmpfs /run --tmpfs /run/lock ghcr.io/futrou/serverlet:26.04
```

The Nasua runtime sets this up by itself for containers that run systemd.

### Desktop

When the machine has a screen at `/dev/fb0`, as a Nasua sandbox does, systemd starts Xorg on it (`fbdev` for the screen, `evdev` for the keyboard at `/dev/input/event0` and the pointer at `event1`) and runs Xfce as the `serverlet` user. As on an ordinary desktop, only that user and root can connect to the display. Logging out starts a new session. Plain Docker has no screen, so there the image runs like the normal one. Running the desktop on Nasua has not been verified yet.

## Development

### Requirements
- **Docker** with BuildKit

### Build
```bash
make build   # both images, for this host's architecture
```

### Tests
```bash
make test    # or make test-server, make test-desktop
```

`NASUA_RUNTIME=<runtime> make test-desktop` also checks the running desktop session on a Nasua runtime of your Docker.

## Release

A push or pull request only builds and tests. Images are published to the GitHub registry and Docker Hub by a release.

Steps to release a new version:
1. The patch number bumps itself. For a new major or minor version, set `VERSION` in `.env`, e.g. `26.05.0`
2. Run the **Release** workflow on `main` (**Run workflow**, with an optional version), or push a tag such as `v26.05.0`
3. The release pipeline builds, tests and publishes the images. The **Release** workflow also tags `v{version}`, bumps `.env` and publishes a GitHub release with the changelog
4. Run `git pull` to get the new version
5. Done

## License
[MIT License](LICENSE)
