# Futrou Serverlet images - Security Review Summary

**Branch**: `main`
**Reviewed up to commit**: `a9fa489f5ce2280923a8786e73f11b304c0bf7ae`

- **Scope audited:** incremental run (run-2): the changes from `d1657df` to this commit and the code they touch, plus a recheck of the five earlier findings. The first run covered the whole repository at `d1657df`.
- **Run:** `quick` profile, so this is a **partial pass**. Six agents: two hunters, one coverage critic, three verifiers (one of them rechecked both unchanged findings). Target code ran only offline against dummy data.

**Result:** no new findings. Three earlier findings are still open, one needs hosted settings checked, one is fixed.

## Findings summary

| # | Severity | Status | Finding | Exploitable since |
|---|---|---|---|---|
| 1 | 🟡 Medium | Open | Any local account can connect to the desktop X server and control the serverlet session | 2026-12-30 |
| 2 | 🟡 Medium | Open | Mozilla key pin accepts extra keys in the downloaded key file | 2026-12-30 |
| 3 | 🔵 Low | Open | python-vm can install an older signed Python under a newer version name | 2026-12-30 |
| 4 | Unrated | Needs validation | Branch builds can write the published images and the build cache that releases use | 2026-12-30 |
| 5 | Unrated | Fixed | A tag push could advance GitLab `main` to an unmerged commit | 2026-12-30 |

## Findings

### 🟡 1. Any local account can connect to the desktop X server and control the serverlet session

**Severity:** Medium
**File:** `src/etc/systemd/system/futrou-desktop.service:9`, `src/usr/local/bin/futrou-session:4`
**Exploitable since:** 2026-12-30
**Status:** Open

**Problem.** In the desktop image, futrou-desktop.service starts Xorg :0 through xinit with no -auth, so the server accepts local clients of any uid. The xhost +SI:localuser:serverlet call only adds an entry and restricts nothing. nobody or www-data can connect and act as a full X client of the desktop of serverlet, which has passwordless sudo. The unit starts the X server without an authorization file. xinit, unlike startx, creates no cookie, and nothing else in the image adds one.

**Impact.** A low-privileged local account can read and inject input on the serverlet desktop, and through that session reach root. Desktop images with a screen only.

**Suggested fix.** Create a fresh cookie before each start, pass it to Xorg with -auth and to xinit and xhost through XAUTHORITY, and keep the SI:localuser:serverlet entry. root processes without XAUTHORITY (sudo of a GUI program) then lose access; add SI:localuser:root if that should keep working. Test that runuser -u nobody -- env DISPLAY=:0 xset q fails.

`src/etc/systemd/system/futrou-desktop.service`:
```
Environment=XAUTHORITY=/run/futrou-desktop.xauth
ExecStartPre=/usr/bin/install -d -m 700 -o serverlet -g serverlet /run/user/1000
ExecStartPre=/bin/sh -c 'umask 077; rm -f "$$XAUTHORITY"; xauth -q -f "$$XAUTHORITY" add :0 . "$$(mcookie)"'
ExecStart=/usr/bin/xinit /usr/local/bin/futrou-session -- /usr/bin/Xorg :0 -auth /run/futrou-desktop.xauth -sharevts -noreset -s 0 -dpms vt1
```

**Verification.** Rechecked at a9fa489 (run-2), including a rerun in the current desktop image: still applies, code unchanged. Screen capture, keystroke injection and the sudo step follow from X11 client access but were not run. The screen was emulated, and the edited unit was not booted under systemd.

### 🟡 2. Mozilla key pin accepts extra keys in the downloaded key file

**Severity:** Medium
**File:** `src/opt/futrou/install/desktop.sh:18`, `src/opt/futrou/install/desktop.sh:26`
**Exploitable since:** 2026-12-30
**Status:** Open

**Problem.** desktop.sh downloads the Mozilla apt key file, checks only that the pinned fingerprint appears somewhere in it, then uses the whole file as signed-by. A file holding the real key plus another passes, and apt accepts a repository signed only by the other key. The grep tests that the pinned key is present, not that it is the only key; the file is never reduced to the pinned key.

**Impact.** Attacker packages run as root in the desktop image build and ship in the desktop image; the extra key stays in the image, so later apt upgrades trust it too.

**Suggested fix.** Ship the Mozilla public key in src/usr/share/futrou/keys instead of downloading it, or import the download into a temporary keyring and export only the pinned fingerprint into signed-by.

**Verification.** Rechecked at a9fa489 (run-2) on apt 3.2.2 in the current image: still applies. The daily BUILD_DATE argument means the key is now downloaded again at least daily (inferred, not tested). Low is also defensible if a compromised Mozilla HTTPS host is out of scope. sqv was not tested (the image uses gpgv).

### 🔵 3. python-vm can install an older signed Python under a newer version name

**Severity:** Low
**File:** `src/bin/python-vm:149`, `src/bin/python-vm:160`
**Exploitable since:** 2026-12-30
**Status:** Open

**Problem.** python-vm checks a release manager signature on the tarball but never that it is the requested version. Controlled python.org responses can serve an older genuine tarball and bundle, now from any release manager and any series, which is installed and reported as the newer version. go-vm and bun-vm refuse this. The signature binds bytes and signer, not version; unpack strips the Python-X.Y.Z top folder without reading it and nothing checks the built interpreter.

**Impact.** Images or users silently get an older Python with its known vulnerabilities under a newer version name.

**Suggested fix.** Before unpacking, require the only top folder of the tarball to be Python-$version, and add a test with a mismatching tarball. This does not stop an attacker from omitting newer releases from the unsigned list.

`src/bin/python-vm`:
```
unpack() {
    [[ "$(tar -tJf "$1" | cut -d/ -f1 | sort -u)" == "Python-$2" ]] || die "the download is not Python $2"
    mkdir "$TMP/source"
    tar -xJf "$1" -C "$TMP/source" --strip-components=1 --no-same-owner
}
# in install(): unpack "$TMP/$file" "$version"
```

**Verification.** Rerun at a9fa489 (run-2) with stubbed curl and cosign: still applies and is wider, since signers are no longer tied to a series (3.18 and later were refused before). Restoring the per-series identity and issuer pairs is recommended hardening. Real Sigstore verification and a real CPython build were not run.

### 4. Branch builds can write the published images and the build cache that releases use

**Severity:** Unrated
**File:** `.github/workflows/build.yml:10`, `scripts/publish.sh:53`
**Exploitable since:** 2026-12-30
**Status:** Needs validation

**Problem.** Every branch push runs that branch's own workflow and scripts with packages: write and a registry login, and uses the same cache refs that main and v* builds import. The manifests job then copies mutable per-architecture tags from ghcr.io to every registry, including Docker Hub. Someone who can push a branch but not main or a v* tag could get content into published images. Release and branch refs are separated only by conditions in files the branch itself controls; the cache is not scoped by ref and release images are joined by tag, not digest.

**Impact.** If such a principal exists, altered images could reach every machine that pulls them. If everyone who can push a branch can also release, this is hardening only.

**Suggested fix.** If less trusted people must push branches, editing permissions or conditions in the YAML does not help, as the branch controls those files. Limit Actions access on the package, publish with a credential held only by the main environment, and do not import a branch-writable cache in release builds. Joining by digest helps but does not stop direct tag overwrites.

**To decide it.** Whether anyone can push branches (also through the GitLab mirror) but not change main or create v* tags; Whether the main environment admits only main and v* tags; The access settings of the serverlet and serverlet-cache packages; Whether whatever lets the release job push main also lets a branch run do so. Read the branch and tag rulesets, the collaborator list, the GitLab mirror credential, the environment deployment rules and both package access settings.


### 5. A tag push could advance GitLab `main` to an unmerged commit

**Status:** Fixed. `.github/workflows/mirror.yml:40` now pushes `main` only when the run is for `refs/heads/main`. Checked with a local bare repository: tag and branch runs leave mirror `main` unchanged.

## Hardening notes (not findings)

- `python-vm` accepts any of five release managers for any Python series, with identity and issuer matched separately. Pair them per series again.
- Both images ship the same non-empty `/etc/machine-id`; empty it at the end of the build.
- `Dockerfile:20` pipes `https://futrou.com/install.sh` with `latest` into bash with no pin or checksum, now refetched daily. What the script verifies itself was not checked.
- The "already released" check covers only `main` and treats any `git ls-remote` error as unreleased. A `v*` tag can republish a released version, and publishing an older version moves `latest` and `major.minor` back.
- `cancel-in-progress: true` can stop a publish or release half way. Publishing runs share mutable per-architecture tags.
- `mirror.yml` takes GitLab's host key from `ssh-keyscan`, expands the secret into script text and passes tag names to `git push` as bare arguments.
- The base image is referenced by tag, the Mozilla apt pin covers every package, and ruby-vm's checksum comes from the same origin as the download.
- `.dockerignore` does not exclude stray local files under `src/`.
- From run-1: `node.gpg` still holds keys of past Node releasers.

## Not covered

The contents of the shipped keyrings (unchanged since the first run, never reviewed), arm64 images, real Sigstore verification, and all GitHub, GitLab and registry settings.
