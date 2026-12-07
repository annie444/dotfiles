# Tools installed earlier in this apply aren't on chezmoi's PATH yet.
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$HOME/.deno/bin:$HOME/.atuin/bin:/opt/homebrew/bin:/usr/local/bin:$PATH:$HOME/.local/share/mise/shims"
if [ "$(id -u)" -eq 0 ]; then sudo() { "$@"; }; fi
