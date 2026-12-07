#!/bin/sh
# chezmoi `read-source-state.pre` hook (see .chezmoi.toml.tmpl).
# Installs the 1Password CLI, signs in, and writes the age key chezmoi needs to decrypt files.
# It runs before EVERY chezmoi command, so the fast path below must stay first and cheap.
#
# Args: <pm: brew|dnf|el|apt|pacman> <desktop: true|false> <sudo: true|false>

key="$HOME/key.txt"
# chezmoi's built-in age refuses identity files other users can read.
if [ -s "$key" ]; then chmod 600 "$key" 2>/dev/null; exit 0; fi

set -eu

pm="${1:-}"
desktop="${2:-false}"
have_sudo="${3:-true}"
if [ -z "$pm" ]; then
  echo "bootstrap: ~/key.txt is missing and no host info was passed; re-run 'chezmoi init'" >&2
  exit 1
fi

# chezmoi's PATH won't include freshly installed tools.
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
if [ "$(id -u)" -eq 0 ]; then sudo() { "$@"; }; fi
trap 'rm -f "$key.tmp"' EXIT

say() { printf '\033[1;35m==> %s\033[0m\n' "$*" >&2; }

# Official release zip -> ~/.local/bin. Used where there's no package (Arch) or no root.
# ponytail: trusts HTTPS from agilebits.com; add `gpg --verify op.sig` if that's not enough.
install_op_zip() {
  case "$(uname -m)" in
    x86_64 | amd64) arch=amd64 ;;
    aarch64 | arm64) arch=arm64 ;;
    *) echo "bootstrap: unsupported CPU $(uname -m)" >&2 && exit 1 ;;
  esac
  os=$(uname -s | tr '[:upper:]' '[:lower:]')
  ver=$(curl -fsSL https://app-updates.agilebits.com/check/1/0/CLI2/en/2.0.0/N | sed -n 's/.*"version":"\([^"]*\)".*/\1/p')
  tmp=$(mktemp -d)
  curl -fsSL -o "$tmp/op.zip" "https://cache.agilebits.com/dist/1P/op2/pkg/v$ver/op_${os}_${arch}_v$ver.zip"
  if command -v unzip >/dev/null; then
    unzip -q "$tmp/op.zip" op -d "$tmp"
  else
    python3 -c 'import sys, zipfile; zipfile.ZipFile(sys.argv[1]).extract("op", sys.argv[2])' "$tmp/op.zip" "$tmp"
  fi
  mkdir -p "$HOME/.local/bin"
  cp "$tmp/op" "$HOME/.local/bin/op"
  chmod 0755 "$HOME/.local/bin/op"
  rm -rf "$tmp"
}

install_op() {
  command -v op >/dev/null && return 0
  say "Installing the 1Password CLI"
  if [ "$have_sudo" != true ]; then
    install_op_zip
    return 0
  fi
  case "$pm" in
    brew)
      if ! command -v brew >/dev/null; then
        say "Installing Homebrew (this also installs the Xcode Command Line Tools)"
        sudo -v # cache credentials so the non-interactive installer can use sudo
        NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
      fi
      brew install --cask 1password-cli
      if [ "$desktop" = true ]; then brew install --cask 1password; fi
      ;;
    dnf | el)
      sudo rpm --import https://downloads.1password.com/linux/keys/1password.asc
      # shellcheck disable=SC2016 # $basearch is a dnf variable, not shell
      printf '%s\n' '[1password]' 'name=1Password Stable Channel' \
        'baseurl=https://downloads.1password.com/linux/rpm/stable/$basearch' \
        'enabled=1' 'gpgcheck=1' 'repo_gpgcheck=1' \
        'gpgkey=https://downloads.1password.com/linux/keys/1password.asc' |
        sudo tee /etc/yum.repos.d/1password.repo >/dev/null
      sudo dnf install -y 1password-cli
      if [ "$desktop" = true ]; then sudo dnf install -y 1password; fi
      ;;
    apt)
      arch=$(dpkg --print-architecture)
      curl -fsSL https://downloads.1password.com/linux/keys/1password.asc |
        sudo tee /usr/share/keyrings/1password-archive-keyring.asc >/dev/null
      echo "deb [arch=$arch signed-by=/usr/share/keyrings/1password-archive-keyring.asc] https://downloads.1password.com/linux/debian/$arch stable main" |
        sudo tee /etc/apt/sources.list.d/1password.list >/dev/null
      sudo apt-get update -q
      sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y 1password-cli
      if [ "$desktop" = true ]; then sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y 1password; fi
      ;;
    pacman)
      install_op_zip
      if [ "$desktop" = true ]; then
        if command -v paru >/dev/null; then
          paru -S --needed --noconfirm 1password
        else
          say "No AUR helper found: install the 1Password app later with 'paru -S 1password'"
        fi
      fi
      ;;
  esac
}

signin() {
  if [ "$desktop" = true ]; then
    say "Open the 1Password app, sign in, and enable Settings > Developer > 'Integrate with 1Password CLI'."
    printf 'Press Enter when done, or type "c" and Enter to sign in from the terminal instead: ' >&2
    read -r answer </dev/tty
    [ "$answer" = c ] || return 0
  fi
  if [ -z "$(op account list 2>/dev/null)" ]; then
    say "Signing in to 1Password: you'll need your sign-in address, email, Secret Key and password"
    eval "$(op account add --signin)"
  else
    eval "$(op signin)"
  fi
}

install_op
signin
umask 077
op read "op://Dev/age key/key.txt" >"$key.tmp"
[ -s "$key.tmp" ] || { echo "bootstrap: 1Password returned an empty age key" >&2 && exit 1; }
mv "$key.tmp" "$key"
say "age key written to $key"
