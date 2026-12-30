# src/ mirrors the file system of the image: files are copied to the same path, and the scripts in
# /opt/futrou/install do the installing.
# Every ARG comes from .env (scripts/build.sh passes them), there are no defaults here
ARG UBUNTU_VERSION
FROM ubuntu:${UBUNTU_VERSION} AS futrou-cli

ENV DEBIAN_FRONTEND=noninteractive \
    FUTROU_INSTALL=/out

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl gnupg \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /var/cache/apt/* /var/log/* /tmp/* /var/tmp/* /root/.bash_history

RUN curl --fail --location --silent --show-error https://futrou.com/install.sh \
    | bash -s -- latest \
    && test -x /out/bin/futrou \
    && rm -rf /var/log/* /tmp/* /var/tmp/* /root/.bash_history

FROM ubuntu:${UBUNTU_VERSION} AS base

COPY src/opt/futrou/install/packages.sh /opt/futrou/install/
RUN /opt/futrou/install/packages.sh

FROM base AS runtimes

ARG NODE_VERSION
ARG BUN_VERSION
ARG RUBY_VERSION
ARG GO_VERSION
ARG PYTHON_VERSION

# The image's own version managers download each runtime from its project and verify it
COPY src/bin/ /bin/
COPY src/usr/share/futrou/keys/ /usr/share/futrou/keys/
COPY src/opt/futrou/install/build-deps.sh /opt/futrou/install/
RUN /opt/futrou/install/build-deps.sh
# Each variable may list several versions, "26,24": all are installed and the first is the default
RUN for v in $(echo "$NODE_VERSION" | tr , ' '); do node-vm install "$v" || exit 1; done && node-vm global "${NODE_VERSION%%,*}"
RUN for v in $(echo "$BUN_VERSION" | tr , ' '); do bun-vm install "$v" || exit 1; done && bun-vm global "${BUN_VERSION%%,*}" \
    && mkdir -p /opt/bun/bin
RUN for v in $(echo "$RUBY_VERSION" | tr , ' '); do RUBY_CONFIGURE_OPTS=--disable-install-doc ruby-vm install "$v" || exit 1; done \
    && ruby-vm global "${RUBY_VERSION%%,*}" && ruby-vm rehash
RUN for v in $(echo "$GO_VERSION" | tr , ' '); do go-vm install "$v" || exit 1; done && go-vm global "${GO_VERSION%%,*}"
RUN for v in $(echo "$PYTHON_VERSION" | tr , ' '); do python-vm install "$v" || exit 1; done && python-vm global "${PYTHON_VERSION%%,*}"

FROM base AS server

ARG SERVERLET_IMAGE_NAME
ARG SERVERLET_IMAGE_VERSION

# Owned by the serverlet user, so it can install more versions without sudo
COPY --from=runtimes --chown=1000:1000 /opt/nvm /opt/nvm
COPY --from=runtimes --chown=1000:1000 /opt/bvm /opt/bvm
COPY --from=runtimes --chown=1000:1000 /opt/bun /opt/bun
COPY --from=runtimes --chown=1000:1000 /opt/rbenv /opt/rbenv
COPY --from=runtimes --chown=1000:1000 /opt/gvm /opt/gvm
COPY --from=runtimes --chown=1000:1000 /opt/pvm /opt/pvm
COPY --from=futrou-cli /out/bin/futrou /bin/futrou

# Everything of src/, then one step that sets the system up, fixes owners and modes and drops the desktop files
# /bin is a link in Ubuntu, which a copied folder cannot replace, so src/bin is copied on its own
COPY --exclude=bin src/ /
COPY src/bin/ /bin/
ENV SERVERLET_IMAGE_VERSION="${SERVERLET_IMAGE_VERSION}" \
    SERVERLET_IMAGE="${SERVERLET_IMAGE_NAME}:${SERVERLET_IMAGE_VERSION}"
RUN /opt/futrou/install/system.sh

ENV LANG=en_US.UTF-8 \
    LANGUAGE=en_US:en \
    LC_ALL=en_US.UTF-8 \
    TZ=Etc/UTC \
    HISTFILE=/dev/null \
    BUN_INSTALL=/opt/bun \
    GOPATH=/srv/go \
    PATH=/opt/nvm/current/bin:/opt/bvm/current/bin:/opt/bun/bin:/opt/rbenv/shims:/opt/gvm/current/bin:/opt/pvm/current/bin:${PATH} \
    SYSTEMD_LOG_LEVEL=warning
WORKDIR /srv
STOPSIGNAL SIGRTMIN+3
# systemd runs as root; log in as the serverlet user
CMD ["/sbin/init"]
