#!/usr/bin/env bash
set -euo pipefail

install_node() {
    : "${NODE_VERSION:?NODE_VERSION must be set}"
    : "${NVM_VERSION:?NVM_VERSION must be set}"
    git clone --depth 1 --branch "v${NVM_VERSION}" https://github.com/nvm-sh/nvm.git "$NVM_DIR"
    source "$NVM_DIR/nvm.sh"
    nvm install "$NODE_VERSION" --no-progress
    nvm alias default "$NODE_VERSION"
    nvm use default
    mkdir -p /etc/profile.d
    cat > /etc/profile.d/nvm.sh <<'EOF'
if [ -n "${BASH_VERSION:-}" ]; then
    export NVM_DIR=/opt/nvm
    [ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"
    nvm use default --silent >/dev/null
fi
EOF
}

install_bun() {
    : "${BUN_VERSION:?BUN_VERSION must be set}"
    curl --fail --location --silent --show-error https://bun.com/install \
        | bash -s -- "bun-v${BUN_VERSION}"
}

install_ruby() {
    : "${RUBY_VERSION:?RUBY_VERSION must be set}"
    git clone --depth 1 https://github.com/rbenv/ruby-build.git /tmp/ruby-build
    RUBY_CONFIGURE_OPTS="--disable-install-doc" \
        /tmp/ruby-build/bin/ruby-build "$RUBY_VERSION" "$RUBY_ROOT/$RUBY_VERSION"
    rm -rf /tmp/ruby-build
}

install_go() {
    : "${GO_VERSION:?GO_VERSION must be set}"
    : "${TARGETARCH:?TARGETARCH must be set by Docker BuildKit}"
    case "$TARGETARCH" in
        amd64|arm64) GOARCH="$TARGETARCH" ;;
        *) echo "Unsupported Go target architecture: $TARGETARCH" >&2; exit 1 ;;
    esac
    local archive="go${GO_VERSION}.linux-${GOARCH}.tar.gz"
    curl --fail --location --silent --show-error "https://go.dev/dl/${archive}" -o "/tmp/${archive}"
    local checksum
    checksum="$(curl --fail --location --silent --show-error 'https://go.dev/dl/?mode=json&include=all' \
        | jq -r --arg archive "$archive" '[.[] | .files[] | select(.filename == $archive) | .sha256][0] // empty')"
    if [[ ! "$checksum" =~ ^[[:xdigit:]]{64}$ ]]; then
        echo "Could not find Go SHA-256 for ${archive}" >&2
        exit 1
    fi
    printf '%s  %s\n' "$checksum" "/tmp/${archive}" | sha256sum --check --status
    tar -xzf "/tmp/${archive}" -C /opt
    rm -f "/tmp/${archive}"
}

case "${1:-}" in
    node) install_node ;;
    bun) install_bun ;;
    ruby) install_ruby ;;
    go) install_go ;;
    *) echo "Usage: $0 {node|bun|ruby|go}" >&2; exit 64 ;;
esac
