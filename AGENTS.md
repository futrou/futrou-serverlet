# Futrou Serverlet Image

Ubuntu based container images for Futrou Serverlets: the normal image (`Dockerfile`) and the desktop
one (`Dockerfile.desktop`), which builds on it. `src/` mirrors the file system of the image, the version
managers are in `src/bin/`, and build, test and publish scripts are in `scripts/`.

## After every change, keep these in sync

- **Versions:** `.env` is tracked and holds the image name, release version and runtime
  versions. `README.md` repeats them, so update both together. Never put secrets in `.env`.
  `VERSION` is the next version to release: CI bumps its patch number after each one.
- **Both images:** what belongs to every machine goes into `Dockerfile`, only the desktop into
  `Dockerfile.desktop`. A file in `src/` for the desktop must be removed by `system.sh`.
- **Version managers:** each is a self-contained script, without a shared helper. Download only over
  HTTPS and verify what is downloaded. Other names are links made in `system.sh`, never copies or
  links in `src/`.
- **Tests:** cover new behaviour in `scripts/test.sh`.
- **Docs:** update `README.md` when behaviour, tags or commands change.

## Before every commit

- Do not rebuild and retest before every commit: `make build` and `make test` take long. Run them once
  when a piece of work on the images or scripts is finished, and fix failures instead of committing around them.
- **HARD RULE: every commit subject starts with its type, then ` - `, then the real message**
  (`Feat - add Deno to the full image`, `Fix - keep the locale in login shells`,
  `Docs - describe repository mirroring`). Types: `Feat` (new feature or behaviour), `Fix`
  (bug fix), `Perf`, `Refactor`, `Docs`, `Test`, `Build` (build, CI, dependencies, release),
  `Chore` (everything else, such as removing unused code). One type per commit: split a commit
  that is both a feature and a fix. The message says what changed for the user, short and
  imperative, not "update stuff".
- Never name dependencies or their versions in a commit message; write what it means
  (`Build - security fixes and upgrades of 3 dependencies`).
- Build, test and commit once per finished piece of work, not per tweak.
- **Do not add a `Co-Authored-By` line** (or any other co-author/attribution trailer) to commits.
- Commit as `Futrou Team <info@futrou.com>`.

## Repositories

- GitHub (`origin`) and GitLab (`gitlab`) mirror each other. GitLab mirrors to GitHub through
  its project settings and GitHub mirrors to GitLab with `.github/workflows/mirror.yml`.
  Do not add a `.gitlab-ci.yml`.
- `.github/workflows/build.yml` builds and tests every image on `amd64` and `arm64`; only a release
  (the Release workflow or a `v*` tag) publishes to `ghcr.io/futrou/serverlet`, always moving `latest`.
- Do not rewrite pushed history on `main`: the mirror can bring the old commits back.
