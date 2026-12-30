FROM ubuntu:26.04 AS futrou-cli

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

FROM ubuntu:26.04 AS runtimes

ARG NODE_VERSION
ARG NVM_VERSION
ARG BUN_VERSION
ARG RUBY_VERSION
ARG GO_VERSION
ARG TARGETARCH

ENV DEBIAN_FRONTEND=noninteractive \
    NVM_DIR=/opt/nvm \
    BUN_INSTALL=/opt/bun \
    RUBY_ROOT=/opt/rubies

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        autoconf \
        bison \
        build-essential \
        ca-certificates \
        curl \
        git \
        jq \
        libdb-dev \
        libffi-dev \
        libgmp-dev \
        libgdbm-compat-dev \
        libgdbm-dev \
        libncurses-dev \
        libreadline-dev \
        libssl-dev \
        libyaml-dev \
        unzip \
        zlib1g-dev \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /var/cache/apt/* /var/log/* /tmp/* /var/tmp/* /root/.bash_history

COPY src/langs/ /tmp/langs/
RUN /tmp/langs/install.sh node
RUN /tmp/langs/install.sh bun
RUN /tmp/langs/install.sh ruby
RUN /tmp/langs/install.sh go
RUN rm -rf /tmp/langs /tmp/* /var/tmp/* /root/.bash_history /root/.cache /var/log/*

FROM ubuntu:26.04 AS full

ARG IMAGE_VERSION=26.04
ARG NODE_VERSION
ARG RUBY_VERSION

ARG DEBIAN_FRONTEND=noninteractive
ENV DEBIAN_FRONTEND=${DEBIAN_FRONTEND} \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=Etc/UTC

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        bash \
        ca-certificates \
        curl \
        dnsutils \
        git \
        iproute2 \
        iputils-ping \
        jq \
        libatomic1 \
        libdb5.3t64 \
        libffi8 \
        libgmp10 \
        libgdbm-compat4t64 \
        libgdbm6t64 \
        libncurses6 \
        libreadline8t64 \
        libssl3t64 \
        libstdc++6 \
        libyaml-0-2 \
        locales \
        netcat-openbsd \
        procps \
        systemd \
        systemd-sysv \
        tzdata \
        wget \
        xz-utils \
        zip \
        unzip \
        zlib1g \
    && locale-gen en_US.UTF-8 \
    && sed -i "s|^PRETTY_NAME=.*|PRETTY_NAME=\"Futrou Serverlet/Ubuntu ${IMAGE_VERSION}\"|" /etc/os-release \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /var/cache/apt/* /var/log/* /tmp/* /var/tmp/* /root/.bash_history /home/*/.bash_history

ENV LANG=en_US.UTF-8 \
    LANGUAGE=en_US:en \
    LC_ALL=en_US.UTF-8 \
    HISTFILE=/dev/null

COPY --from=runtimes /opt/nvm /opt/nvm
COPY --from=runtimes /opt/bun /opt/bun
COPY --from=runtimes /opt/rubies /opt/rubies
COPY --from=runtimes /opt/go /opt/go
COPY --from=runtimes /etc/profile.d/nvm.sh /etc/profile.d/nvm.sh
COPY --from=futrou-cli /out/bin/futrou /bin/futrou
ENV NVM_DIR=/opt/nvm \
    BUN_INSTALL=/opt/bun \
    GOPATH=/srv/go \
    PATH=/opt/nvm/versions/node/v${NODE_VERSION}/bin:/opt/bun/bin:/opt/rubies/${RUBY_VERSION}/bin:/opt/go/bin:${PATH}
WORKDIR /srv
COPY src/systemd/journald.conf /etc/systemd/journald.conf.d/container.conf
COPY src/systemd/system.conf /etc/systemd/system.conf.d/container.conf
ENV container=docker \
    SYSTEMD_LOG_LEVEL=warning
STOPSIGNAL SIGRTMIN+3
CMD ["/sbin/init"]
