#!/bin/sh
set -eu

NEOVIM_VERSION="${VERSION:-latest}"

if [ "${NEOVIM_VERSION}" = "latest" ]; then
    RELEASE_URL="https://github.com/neovim/neovim/releases/latest/download/"
else
    RELEASE_URL="https://github.com/neovim/neovim/releases/download/v${NEOVIM_VERSION}/"
fi

echo "Installing neovim ${RELEASE_URL}"

curl -fL "${RELEASE_URL}nvim-linux-x86_64.tar.gz" -o /tmp/nvim-linux-x86_64.tar.gz
tar -C /opt -xzf /tmp/nvim-linux-x86_64.tar.gz
rm -rf /tmp/nvim-linux-x86_64.tar.gz

ln -s /opt/nvim-linux-x86_64/bin/nvim /usr/local/bin/nvim

if [ -n "${GITCONFIG+x}" ]; then
    echo "Setup git config ${GITCONFIG}"
    git clone "${GITCONFIG}" ~/.config/nvim
else
    echo "No git config set"
fi