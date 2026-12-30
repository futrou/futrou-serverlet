# Futrou Serverlet Images

Ubuntu based container images for workloads managed by Futrou Serverlets.

| Image | Contents |
| --- | --- |
| `futrou/serverlet:26.04` | Full image with common tools and Node.js, Bun, Ruby, and Go |
| `futrou/serverlet:26.04-min` | Minimal Ubuntu image with systemd and Futrou CLI, without language runtimes |

Both images are based on `ubuntu:26.04` and are published for `linux/amd64` and `linux/arm64`. The unqualified tags are multi-platform indexes, so Docker selects the right architecture automatically.

Both images include the latest Futrou CLI release at build time as `/bin/futrou`. The build uses Futrou's installer and verifies the downloaded release signature. Ubuntu and Debian locale settings use English (`en_US.UTF-8`). Package caches, build logs, temporary files, and shell history are removed from the final image layers.

The full image's runtime versions are pinned in `.env`: Node.js `26.15.0`, Bun `1.4.5`, Ruby `4.0.10`, and Go `1.27.4`. Node.js 26 is the current LTS line. Bun and Go do not publish LTS channels, so their current stable releases are pinned; Ruby 4.0 is a maintained upstream branch. Change the version fields in `.env` to update them. The minimal image deliberately omits all four runtimes.

Both images start systemd as PID 1, without application services. Journald uses volatile storage and forwards warning-level messages to the container console. Systemd's log level defaults to `warning`; override it with the native `SYSTEMD_LOG_LEVEL` environment variable. Systemd does not provide an environment setting for text versus JSON output; use `journalctl --output=json` when reading the journal as JSON.

Systemd needs `/run` and `/run/lock` as tmpfs mounts and a writable delegated cgroup hierarchy at runtime. A default Docker container with a read-only cgroup mount exits during systemd startup.

## Pull

```sh
docker pull futrou/serverlet:26.04
docker pull futrou/serverlet:26.04-min
```

Architecture-specific tags are available as `26.04-amd64`, `26.04-arm64`, `26.04-min-amd64`, and `26.04-min-arm64`. The moving tags `latest` and `latest-min` follow the latest published version; their architecture-specific companions use `latest-amd64`, `latest-arm64`, `latest-min-amd64`, and `latest-min-arm64`.

## Build locally

Requires Docker with BuildKit enabled.

```sh
make build
```

This detects the host OS and architecture, builds both `Dockerfile` and `Dockerfile.min`, and tags them for that architecture, such as `futrou/serverlet:26.04-amd64` and `futrou/serverlet:26.04-min-amd64`. Images report `Futrou Serverlet/Ubuntu 26.04` and start in `/srv`. Pass a different release tag as the first argument when needed.

## Test local images

After building, run the image checks with:

```sh
make test
```

This checks both image variants, including language runtime versions, Futrou CLI, locale, working directory, OS name, and the absence of language runtimes in the minimal image. Use `make test-full` or `make test-min` to check one variant. Runtime installation and smoke test scripts live in `src/langs/`; systemd configuration lives in `src/systemd/`.

## Publish

Publishing requires Docker Buildx with support for `linux/amd64` and `linux/arm64`, plus Docker Hub credentials:

```sh
export DOCKERHUB_USERNAME=your-dockerhub-user
export DOCKERHUB_TOKEN=your-dockerhub-token
make publish
```

`make publish` runs `scripts/publish.sh`, which builds and pushes both Dockerfiles for the host architecture. Run it on both an `amd64` and an `arm64` host, then run `scripts/publish-manifests.sh` once to create the combined versioned and moving manifest tags. CI does not publish images.

## Versioning

The tracked `.env` file defines `NAME`, `VERSION`, and `REGISTRY_URL`. Update `VERSION` for each release. To publish a different version than the one in `.env`, pass it as the first argument to both scripts.

## Repository mirroring

GitHub (`origin`) and GitLab (`gitlab`) mirror each other: a push of `main` or a tag to one is pushed to the other.

- `.github/workflows/mirror.yml` mirrors to GitLab and needs the `GITLAB_SSH_KEY` GitHub Actions secret.
- `.gitlab-ci.yml` mirrors to GitHub and needs the `GITHUB_SSH_KEY` GitLab CI/CD variable.
