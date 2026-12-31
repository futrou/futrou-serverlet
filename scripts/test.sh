#!/bin/bash
# Usage: test.sh [server|desktop|all] [version]. Tests the images made by build.sh.
# Plain Docker has no screen, so the desktop session runs on a virtual one, and on the sandbox screen only with
# NASUA_RUNTIME set to a Nasua runtime of this Docker (for example nasua-host).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source .env
VARIANT="${1:-all}"
VERSION="${2:-$VERSION}"
ARCH="$(uname -m)"
case "$ARCH" in
    x86_64) ARCH=amd64 ;;
    aarch64|arm64) ARCH=arm64 ;;
    *) echo "Unsupported architecture: $ARCH" >&2; exit 1 ;;
esac
CONTAINER=""
trap '[[ -z "$CONTAINER" ]] || docker rm -f "$CONTAINER" >/dev/null' EXIT

# Boots the image with systemd as PID 1, without a privileged container
boot() {
    CONTAINER="$(docker run -d --cgroupns=private --security-opt writable-cgroups=true \
        --tmpfs /run --tmpfs /run/lock "$1")"
    local state=""
    for _ in $(seq 60); do
        state="$(docker exec "$CONTAINER" systemctl is-system-running 2>/dev/null || true)"
        [[ "$state" == running || "$state" == degraded ]] && break
        sleep 1
    done
    if [[ "$state" != running ]]; then
        echo "systemd is '$state' instead of running" >&2
        docker logs "$CONTAINER" >&2
        docker exec "$CONTAINER" systemctl --failed --no-pager >&2 || true
        exit 1
    fi
}

remove() {
    docker rm -f "$CONTAINER" >/dev/null
    CONTAINER=""
}

# Docker inside the image. It needs a privileged container, and volumes because it cannot store images on the
# container's own file system. dockerd runs alone here: systemd in a privileged container reaches into the host.
test_docker() {
    CONTAINER="$(docker run -d --privileged -v /var/lib/docker -v /var/lib/containerd --entrypoint dockerd "$1")"
    for _ in $(seq 60); do
        docker exec "$CONTAINER" docker info >/dev/null 2>&1 && break
        sleep 1
    done
    docker exec --user serverlet "$CONTAINER" bash -c '
        set -euo pipefail
        docker compose version >/dev/null && docker buildx version >/dev/null
        docker run --rm busybox true
        printf "FROM busybox\nRUN true\n" | docker build -q - >/dev/null
    ' || { docker logs "$CONTAINER" 2>&1 | tail -20 >&2; exit 1; }
    docker rm -f -v "$CONTAINER" >/dev/null
    CONTAINER=""
}

# The system and the runtimes, as root and as the serverlet user
test_system() {
    local user
    for user in root serverlet; do
        docker run --rm --user "$user" --entrypoint /bin/bash \
            -e NODE_VERSION="$NODE_VERSION" -e BUN_VERSION="$BUN_VERSION" -e RUBY_VERSION="$RUBY_VERSION" \
            -e GO_VERSION="$GO_VERSION" -e PYTHON_VERSION="$PYTHON_VERSION" -e OS_NAME="Futrou Serverlet/Ubuntu $VERSION" -e IMAGE_NAME="$2" -e IMAGE_TAG="$VERSION" \
            "$1" -lc '
                set -euo pipefail
                [[ "$PWD" == /srv ]]
                # Bash with its .bashrc, in a home folder that is the user own
                [[ "$(getent passwd "$(id -un)" | cut -d: -f7)" == /bin/bash ]]
                cmp ~/.bashrc /etc/skel/.bashrc
                [[ -O ~ && -O ~/.bashrc && -f ~/.profile ]]
                # The image has no machine ID, so that no two machines share one
                [[ -f /etc/machine-id && ! -s /etc/machine-id && ! -s /var/lib/dbus/machine-id ]]
                # No shell history of the build is in the image
                [[ ! -e ~/.bash_history ]]
                . /etc/os-release
                [[ "$PRETTY_NAME" == "$OS_NAME" ]]
                [[ "$LANG" == en_US.UTF-8 ]]
                [[ "$(date +%Z)" == UTC && "$(sudo su - serverlet -c "echo \$TZ")" == Etc/UTC ]]
                [[ "$SERVERLET_IMAGE" == "$IMAGE_NAME" ]]
                [[ "$SERVERLET_IMAGE_VERSION" == "$IMAGE_TAG" ]]
                [[ "$(sudo su - serverlet -c "echo \$SERVERLET_IMAGE_VERSION")" == "$IMAGE_TAG" ]]
                [[ "$(sudo su - serverlet -c "echo \$SERVERLET_IMAGE")" == "$IMAGE_NAME" ]]
                [[ ! -e /usr/sbin/policy-rc.d ]]
                # "! command" does not stop a script, so checks that something is not so go through this
                not() { if "$@"; then echo "should have failed: $*" >&2; exit 1; fi; }
                not command -v gcc g++ make
                [[ -z "$(dpkg-query -Wf "\${Package}\n" | grep -E -e "-dev$|^(gcc|g\+\+|clang)(-[0-9]+)?$|^(make|build-essential|cosign)$")" ]]
                sudo -n true
                # Starting a shell prints nothing
                [[ -z "$(bash -lc true 2>&1)" ]]
                [[ -z "$(sudo su - serverlet -c true 2>&1)" ]]
                [[ "$(TERM=xterm bash -ic "echo \"\$PS1\"" 2>/dev/null)" == *"01;32m"* ]]
                futrou version

                # Versions are prefixes ("26"), a list installs all and the first one is the default
                is() { [[ "$1." == "${2%%,*}."* ]] || { echo "expected ${2%%,*}, got $1" >&2; return 1; }; }
                is "$(node --version)" "v$NODE_VERSION"
                is "$(bun --version)" "$BUN_VERSION"
                is "$(ruby -e "print RUBY_VERSION")" "$RUBY_VERSION"
                is "$(go version | awk "{print \$3}")" "go$GO_VERSION"
                for v in ${NODE_VERSION//,/ }; do nvm which "$v" >/dev/null; done
                for v in ${BUN_VERSION//,/ }; do bvm which "$v" >/dev/null; done
                for v in ${GO_VERSION//,/ }; do gvm list | grep -q " go${v}\b"; done
                for v in ${RUBY_VERSION//,/ }; do rbenv versions | grep -q " ${v}\b"; done

                is "$(python -c "import platform; print(platform.python_version())")" "$PYTHON_VERSION"
                python -c "import ssl, sqlite3, lzma, bz2, ctypes, uuid, readline, compression.zstd"
                pip --version >/dev/null
                # The trimmed runtimes still compile and run
                (cd /tmp && printf "package main\nimport \"fmt\"\nfunc main() { fmt.Println() }\n" > hello.go && GOCACHE=/tmp/gocache go run hello.go >/dev/null)
                # Every library that the built runtimes load is in the image
                [[ -z "$(find /opt -type f \( -name "*.so" -o -path "*/bin/*" \) -exec ldd {} + 2>/dev/null | grep "not found")" ]]

                for tool in node bun go ruby python; do "$tool-vm" help >/dev/null; done
                pvm help | grep -qx "Futrou - Python Version Manager"
                nvm help | grep -qx "Futrou - Node Version Manager"
                bvm | grep -qx "Futrou - Bun Version Manager"
                gvm | grep -qx "Futrou - Go Version Manager"
                rbenv | grep -qx "Futrou - Ruby Version Manager"
                is "$(nvm current)" "v$NODE_VERSION"
                is "$(rbenv version)" "$RUBY_VERSION"
                # Login shells of a user do not inherit the container environment
                sudo su - serverlet -c "node --version && bun --version && ruby --version && go version" >/dev/null
            '
    done
    # Installing, switching and removing versions
    # A login shell: it is the shell's PATH that has the user's own versions
    docker run --rm --user serverlet --entrypoint /bin/bash \
        -e NODE_VERSION="$NODE_VERSION" -e BUN_VERSION="$BUN_VERSION" -e GO_VERSION="$GO_VERSION" "$1" -lc '
        set -euo pipefail
        NODE_VERSION="${NODE_VERSION%%,*}" BUN_VERSION="${BUN_VERSION%%,*}" GO_VERSION="${GO_VERSION%%,*}"
        not() { if "$@"; then echo "should have failed: $*" >&2; exit 1; fi; }
        go_default="$(gvm current)"
        nvm install 22
        [[ "$(node --version)" == v22.* ]]
        npm --version >/dev/null
        echo "$NODE_VERSION" > /tmp/.nvmrc && (cd /tmp && nvm use)
        [[ "$(node --version)." == "v$NODE_VERSION."* ]]
        nvm uninstall 22
        not nvm use 22 2>/dev/null

        bvm install 1.2.0
        [[ "$(bun --version)" == 1.2.0 ]]
        bvm use "$BUN_VERSION"
        [[ "$(bun --version)." == "$BUN_VERSION."* ]]
        bvm uninstall 1.2.0

        gvm install go1.25.0 -B
        [[ "$(go version)" == *"go1.25.0 "* ]]
        gvm use "$go_default" --default
        [[ "$(go version)" == *"$go_default "* ]]
        gvm uninstall go1.25.0

        # An archive that the known key did not sign is refused
        sudo cp /usr/share/futrou/keys/bun.gpg /usr/share/futrou/keys/go.gpg
        not gvm install go1.25.0
        [[ "$(gvm current)" == "$go_default" ]]
        [[ "$(gvm list)" != *1.25.0* ]]

        # A Python archive of another version than the one asked for is refused, however it is signed
        mkdir -p /tmp/archive/Python-3.0.0 && tar -cJf /tmp/python.tar.xz -C /tmp/archive Python-3.0.0
        eval "$(sed -n "/^unpack() {/,/^}/p" /bin/python-vm)"
        (die() { exit 1; }; TMP="$(mktemp -d)"; unpack /tmp/python.tar.xz 3.0.0)
        not eval "(die() { exit 1; }; TMP=\"\$(mktemp -d)\"; unpack /tmp/python.tar.xz 3.0.1)"

        # "global" is for all users, "use" only for the user who runs it
        sudo useradd --create-home other
        other() { sudo su - other -c "$1"; }
        nvm global 24 && bvm global 1.3 && rbenv global 3
        nvm use global && bvm use global
        for command in "node --version" "bun --version" "ruby -e \"puts RUBY_VERSION\""; do
            [[ "$(eval "$command")" == "$(other "$command")" ]]
        done
        [[ "$(other "node --version")" == v24.* && "$(other "bun --version")" == 1.3.* ]]
        [[ "$(other "ruby -e \"puts RUBY_VERSION\"")" == 3.* ]]
        nvm use 26 && bvm use 1.4 && rbenv use 4
        [[ "$(node --version)" == v26.* && "$(bun --version)" == 1.4.* && "$(ruby -e "puts RUBY_VERSION")" == 4.* ]]
        [[ "$(npm exec --no -- node --version)" == v26.* ]]
        [[ "$(other "node --version")" == v24.* && "$(other "bun --version")" == 1.3.* ]]
        [[ "$(nvm current)" == v26.* && "$(nvm global)" == v24.* ]]
        nvm use global && rbenv use global
        [[ "$(node --version)" == v24.* && "$(ruby -e "puts RUBY_VERSION")" == 3.* ]]
        not other "nvm global 26"
        nvm global 26 && bvm global 1.4 && rbenv global 4 && bvm use global

        rbenv install --list | grep -qx "$(rbenv version)"
        cd /tmp && rbenv local "$(rbenv version)" && ruby -e "puts 1" && gem --version >/dev/null
    '
}

test_server() {
    local image="${REGISTRY_URL%%,*}/$NAME:${VERSION}-${ARCH}"
    echo "Testing $image"
    test_system "$image" "$NAME:$VERSION"
    test_docker "$image"
    boot "$image"
    docker exec "$CONTAINER" bash -c '[[ "$(cat /proc/1/comm)" == systemd ]] && journalctl -n 1 >/dev/null'
    remove
}

test_desktop() {
    local image="${REGISTRY_URL%%,*}/$NAME:${VERSION}-desktop-${ARCH}"
    echo "Testing $image"
    test_system "$image" "$NAME:$VERSION-desktop"
    boot "$image"
    docker exec "$CONTAINER" bash -c '
        set -euo pipefail
        systemctl is-enabled --quiet futrou-desktop
        command -v Xorg startxfce4 xinit >/dev/null
        [[ -s /usr/share/backgrounds/futrou.png ]]
        grep -q futrou.png /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml
        firefox --version
    '
    remove

    # Without a screen the session does not start, so it gets a virtual one: this runs the real unit and session
    # script, and checks who may connect to their X server. Not privileged, so that it cannot reach the host's screen.
    boot "$image"
    docker exec "$CONTAINER" bash -c '
        set -euo pipefail
        apt-get update -qq
        DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends xserver-xorg-video-dummy >/dev/null
        printf "%s\n" "Section \"ServerFlags\"" "Option \"AutoAddDevices\" \"false\"" EndSection \
            "Section \"Device\"" "Identifier \"screen\"" "Driver \"dummy\"" EndSection > /etc/X11/xorg.conf
        unit=/etc/systemd/system/futrou-desktop.service
        mkdir -p /run/systemd/system/futrou-desktop.service.d
        { printf "[Unit]\nConditionPathExists=\n[Service]\nExecStart=\n"; grep ^ExecStart= "$unit" | sed "s/ vt1$//"; } \
            > /run/systemd/system/futrou-desktop.service.d/test.conf
        systemctl daemon-reload
        systemctl restart futrou-desktop
        for process in Xorg xfce4-session xfwm4 xfdesktop; do
            for _ in $(seq 60); do pgrep -x "$process" >/dev/null && break; sleep 1; done
            pgrep -x "$process" >/dev/null || { journalctl -u futrou-desktop --no-pager >&2; exit 1; }
        done
        # Only the desktop user and root may connect
        connect() { runuser -u "$1" -- env DISPLAY=:0 timeout 10 xset q >/dev/null 2>&1; }
        connect serverlet
        connect root
        if connect nobody; then echo "nobody can connect to the X server" >&2; exit 1; fi
    '
    remove

    [[ -n "${NASUA_RUNTIME:-}" ]] || return 0
    CONTAINER="$(docker run -d --runtime "$NASUA_RUNTIME" "$image")"
    local process
    for process in Xorg xfce4-session xfwm4 xfce4-panel xfdesktop; do
        for _ in $(seq 60); do
            docker exec "$CONTAINER" pgrep -x "$process" >/dev/null 2>&1 && break
            sleep 1
        done
        if ! docker exec "$CONTAINER" pgrep -x "$process" >/dev/null; then
            echo "Not running: $process" >&2
            docker exec "$CONTAINER" journalctl -u futrou-desktop --no-pager >&2 || true
            exit 1
        fi
    done
    remove
}

case "$VARIANT" in
    all) test_server; test_desktop ;;
    server) test_server ;;
    desktop) test_desktop ;;
    *) echo "Usage: $0 [server|desktop|all] [version]" >&2; exit 64 ;;
esac
