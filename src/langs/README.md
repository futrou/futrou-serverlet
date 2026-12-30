# Language runtimes

The full image installs pinned Node.js, Bun, Ruby, and Go versions from `.env` using nvm, Bun's official installer, ruby-build, and the official Go archive. They are built into `/opt` and added to `PATH`.

Node.js is pinned to the current LTS release line. Bun and Go do not publish LTS channels; their pinned versions are the current stable releases. Ruby's pinned release is from an actively maintained upstream branch. Update the version variables in `.env` when refreshing the image.

The minimal image intentionally excludes these runtimes.
