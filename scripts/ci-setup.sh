#!/bin/bash
# Prepares a GitHub runner: the release version, the containerd image store (which can use a registry cache and
# lets one build start from another's local image) and the login to the GitHub registry.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
: "${GITHUB_TOKEN:?}"

. ./.env
# A v* tag names the version, everything else uses the one in .env
if [[ "$GITHUB_REF" == refs/tags/v* ]]; then
    version="${GITHUB_REF_NAME#v}"
else
    version="$SERVERLET_IMAGE_VERSION"
fi
echo "RELEASE_VERSION=$version" >> "$GITHUB_ENV"
echo "CACHE_REPOSITORY=$REGISTRY_URL/$SERVERLET_IMAGE_NAME-cache" >> "$GITHUB_ENV"

config=/etc/docker/daemon.json
current="$(sudo cat "$config" 2>/dev/null || echo '{}')"
sudo mkdir -p "$(dirname "$config")"
jq '.features["containerd-snapshotter"] = true' <<< "$current" | sudo tee "$config" >/dev/null
sudo systemctl restart docker

echo "$GITHUB_TOKEN" | docker login "$REGISTRY_URL" --username "$GITHUB_ACTOR" --password-stdin
