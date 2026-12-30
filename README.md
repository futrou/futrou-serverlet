# Futrou Serverlet Images

Ubuntu 26.04 container images for workloads managed by Futrou Serverlets.

| Image | Contents |
| --- | --- |
| `ghcr.io/futrou/serverlet:26.04` | Ubuntu with systemd, language runtimes and their version managers, Futrou CLI |
| `ghcr.io/futrou/serverlet:26.04-desktop` | The image above plus an Xfce desktop and Firefox |

Both are published for `linux/amd64` and `linux/arm64`, and Docker picks the right one. `26.04`, `latest` and their `-desktop` forms follow the newest patch release, so pin `26.04` to stay on it and still get fixes; a full version such as `26.04.0` stays on its release. Tags of a single architecture end in `-amd64` or `-arm64`.

```sh
docker pull ghcr.io/futrou/serverlet:26.04
docker pull ghcr.io/futrou/serverlet:26.04-desktop
docker pull futrou/serverlet:26.04          # the same images on Docker Hub
```

## What is in the image

- systemd as PID 1, with no application services. Journald keeps the log in memory and forwards warnings to the container console. Set `SYSTEMD_LOG_LEVEL` to change systemd's log level (default `warning`).
- A `serverlet` user (uid 1000) with `sudo` without a password. The image runs as root; log in as `serverlet`. The working directory is `/srv`.
- The latest Futrou CLI at build time as `/bin/futrou`, installed with its signature verified.
- `SERVERLET_IMAGE` names the image, such as `futrou/serverlet:26.04.0` or `futrou/serverlet:26.04.0-desktop`, and `SERVERLET_IMAGE_VERSION` is its release version.
- English locale (`en_US.UTF-8`), UTC time zone and Ubuntu's colored shell prompt.
- Packages are installed without their recommended extras, and no compilers are left in the image. The runtimes come without static libraries, debug symbols of what is compiled here, Node.js headers, Go's own tests and Python's byte code. The normal image is a single layer. Every day's first build takes the newest base image, Ubuntu packages and Futrou CLI.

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

## Build and test

Requires Docker with BuildKit.

```sh
make build   # both images, for this host's architecture
make test    # or make test-server, make test-desktop
```

`NASUA_RUNTIME=<runtime> make test-desktop` also checks the running desktop session on a Nasua runtime of your Docker.

## Versions

`.env` is the one place for the registry, the image name, the release version, the base image and the runtime versions. The build passes them to the Dockerfile, so build with `make build` rather than a bare `docker build`. A runtime version is a prefix such as `26` or `1.4`. Several separated by commas are all installed, and the first one is the default.

## Layout

`src/` mirrors the file system of the image: a file is copied to the same path, and the scripts in `src/opt/futrou/install/` install the rest. The version managers are in `src/bin/`; their other names are links made while the image is built.

## CI and publishing

`.github/workflows/build.yml` runs on every push and pull request. It builds and tests the normal image on `amd64` and `arm64`, then the desktop image on both, each on a native runner. Layers are cached in `ghcr.io/futrou/serverlet-cache`.

Pushes to `main` and `v*` tags also publish to `ghcr.io/futrou/serverlet`, and only when all four builds pass. A push to `main` publishes the version in `.env`; a tag such as `v26.05.0` publishes `26.05.0` instead. A version also moves its `major.minor` tag (`26.04`) and `latest`. A new commit cancels the run of the previous one.

To release by hand, run the **Release** workflow on `main` (**Run workflow**, or `gh workflow run release.yml -f version=26.04.3`); without a version it takes the next patch after the latest release, or the one in `.env` when that is higher. A released version is refused. A push to `main` picks its version the same way.

After publishing from `main`, CI releases that version: it tags the built commit `v<version>`, creates a GitHub release, bumps the patch number in `.env` with a commit on `main`, and starts the GitLab mirror. Pull `main` before your next push.

Every published tag is also on Docker Hub as `futrou/serverlet`, copied there by the same step. It needs `DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN`, of the `main` GitHub environment, which only `main` and `v*` tags may use. The token must be able to write to that repository.

The registries are listed in `REGISTRY_URL` in `.env`. A new one also needs its login in the publish job of `build.yml`.

To publish by hand, run `docker login ghcr.io` and `docker login docker.io`, then `make publish` on an `amd64` and on an `arm64` host, then `scripts/publish.sh "" all manifests` once.

## Repository mirroring

GitHub (`origin`) and GitLab (`gitlab`) mirror each other:

- GitLab to GitHub is configured in the GitLab project's repository mirroring settings. There is no `.gitlab-ci.yml`.
- GitHub to GitLab is done by `.github/workflows/mirror.yml`, which runs on pushes to `main` and of tags, and pushes every tag GitLab does not have yet. The release job also starts it. It needs the `GITLAB_SSH_KEY` secret of the `main` environment.

## License
[MIT License](LICENSE)
