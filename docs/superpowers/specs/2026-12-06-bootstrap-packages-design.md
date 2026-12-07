# Dotfiles bootstrap & package-system redesign (chezmoi-native)

Status: implemented on branch `redesign-bootstrap`. See "Changes during implementation" at the end for where the build departs from the approved plan.

## Context

Running `sh -c "$(curl -fsLS https://get.chezmoi.io)" -- init --apply annie444` on a new machine breaks, and the package scripts
(`run_onchange_install-packages.fish.tmpl`, `.install-password-manager.sh`, `.encryption.sh`) aren't idempotent and are hard to maintain.
Linux support is Fedora-only (dnf hardcoded). Annie also wants to move off asdf.

Root causes found in the repo:
- `.store` (contains `STOP`) is **committed**. On a new machine the read-source-state hook sees it and exits, so 1Password is never installed.
- The hook *appends* the age key (`op read … >> ~/key.txt`) on every run. Its `command` is a relative path, so it only works from `$HOME`.
- `.gitmodules` uses SSH URLs for fish-dots, nvim-dots, wezterm-dots and cheatsheets. `chezmoi init` clones submodules before any SSH keys exist.
  All four repos (and `dotfiles`) are **public**, so HTTPS clones need no auth.
- asdf shows up in the bootstrap, the package script, `run_after_nvim.fish`, `dot_asdfrc`, `dot_asdfscripts/`, and in fish-dots
  (`config.fish`, `functions/{asdf-install,nvim-options,update}.fish`).
- chezmoi's Go code is entirely under `internal/` (verified), so a custom Go tool couldn't import it.

## Decisions (made by Annie)

- **Approach A: chezmoi only.** Templates, `run_onchange_` scripts and data files. No Ansible and no custom binary.
- **Three tool tiers:**
  1. **System package manager** for stable tools (kubectl, vault, helm, sops, age, …): brew on macOS, dnf / apt / pacman on Linux.
  2. **The tool's own installer** for tools that update themselves (uv, atuin, …).
  3. **mise** for runtimes that change often or per project (python, go, node, …), **including ruby and perl** for Neovim's providers.
- **Missing packages fall back to mise.** When a distro doesn't package a tool, mise's `aqua:` / `github:` backends install it (e.g. `aqua:getsops/sops`).
  No `.chezmoiexternal` and no GitHub API calls while chezmoi renders templates.
- **Headless hosts** (server/device) sign in with the `op` CLI in the terminal. Desktops (work/personal) also get the 1Password GUI app.
- **Server targets include RHEL/Rocky/Alma and hosts without sudo.**

## Calls I made (Annie can override)

- **Platforms:** macOS, Fedora, RHEL family (RHEL/Rocky/Alma/CentOS Stream), Debian/Ubuntu, Arch.
  Alpine, Gentoo and SUSE support is dropped. On anything else, `.chezmoi.toml.tmpl` fails with a clear message.
- **One package file:** `.chezmoidata/packages.toml` holds one entry per tool, replacing the duplicated per-manager lists.
- **Tier 2** also covers rustup, bun, deno, pnpm, the claude CLI and mise itself.
- **Through mise's backends:** cargo crates (`cargo:`), go packages (`go:`) and npm/bun globals (`npm:`),
  unless the tool is a stable CLI the distros package (ripgrep, bat, fd, eza, …), which goes to tier 1.
- **Desktop-only:** GUI items (casks, mas, flatpaks, Linux Nerd Fonts, the 1Password GUI) install only when `hosttype` is `work` or `personal`.
- **The age identity stays at `~/key.txt`,** so existing machines don't need migrating.
- **sudo:** a new `promptBoolOnce "sudo"` question (default yes). It's asked once per machine, so no-sudo hosts are explicit rather than guessed.
- **RHEL family:** gets EPEL + CRB; no RPM Fusion and no Terra (Terra is Fedora-only).
- **No-sudo hosts:**
  - Tier 1 is skipped entirely. Every tool with a `fallback` goes through mise; tools without one are skipped and listed in a warning.
  - The login shell is left unchanged (`/etc/shells` needs root). fish is still available through its mise fallback.

## Goals / non-goals / anti-goals

- **Goals:**
  - A fresh init converges on every platform above, with or without sudo.
  - Re-running `chezmoi init --apply` or `chezmoi apply` is safe, and does nothing when nothing changed.
  - Adding a tool means editing one TOML entry.
  - asdf is removed from this repo and from fish-dots.
- **Non-goals:**
  - Changing the `~/.dotfiles/*-dots` → submodule `update` sync workflow.
  - Replacing submodules with `.chezmoiexternal` git repos.
  - Importing GPG keys.
  - Editing the actual app configs.
  - 32-bit ARM.
- **Anti-goals:**
  - Anything a fresh box needs beyond chezmoi + `sh` + `curl` before the bootstrap runs.
  - Prompts or network calls on every `chezmoi` command.
  - Scripts that reinstall when nothing changed.
  - A second templating language.

## Design

### 1. Bootstrap order during `init --apply`

1. **Clone.** chezmoi clones the repo and submodules over **HTTPS**.
   - `.gitmodules`: switch all URLs to `https://github.com/annie444/…`.
   - `dot_config/git/readonly_config.tmpl`: add `[url "git@github.com:"] pushInsteadOf = https://github.com/` so pushes still go over SSH.
2. **Generate config.** `.chezmoi.toml.tmpl` keeps the existing prompts (email, fullName, hosttype, nic) and adds `sudo` (`promptBoolOnce`). Computed data:
   - `pm`: `brew` on darwin. On linux, from `.chezmoi.osRelease.id` + `idLike`:
     - fedora → `dnf`
     - rhel/rocky/almalinux/centos (id or idLike) → `el`
     - debian/ubuntu → `apt`
     - arch → `pacman`
     - anything else → `fail "unsupported distro: …"`
   - `desktop`: true when hosttype ∈ {work, personal}.
   - Hook: `command = "{{ .chezmoi.sourceDir }}/.bootstrap.sh"`, `args = ["{{ $pm }}", "{{ $desktop }}", "{{ $sudo }}"]`. This replaces the relative path.
3. **Hook `hooks.read-source-state.pre` → `.bootstrap.sh`.** It's POSIX `sh` and replaces `.install-password-manager.sh` + `.encryption.sh`.
   - **Fast path, first line:** if `~/key.txt` is non-empty, `exit 0`.
     It runs on every chezmoi command, so it must stay well under 50 ms.
     Don't check `op` on PATH: on a fresh box `op` lands in `/opt/homebrew/bin` or `~/.local/bin`, which aren't on chezmoi's PATH, and no template uses the 1Password functions.
     When the hook does run, it first prepends those dirs to PATH.
   - **Install `op`:**
     - macOS: install Xcode CLT if missing, then Homebrew if missing, then `brew install 1password-cli` (+ `--cask 1password` if desktop).
     - dnf/el/apt with sudo: add 1Password's official signed repo, install `1password-cli` (+ `1password` if desktop).
     - Arch, or **any host without sudo**: download the `op` CLI from 1Password's official zip into `~/.local/bin`.
       Arch desktop GUI comes from AUR via `paru` if present, otherwise print a warning.
   - **Sign in:**
     - Desktop: offer "open the 1Password app, enable Settings → Developer → CLI integration, press Enter".
     - Otherwise: `op account add`.
     - Then `eval "$(op signin)"`.
   - **Write the key:** `umask 077; op read "op://Dev/age key/key.txt" > ~/key.txt.tmp && mv ~/key.txt.tmp ~/key.txt` (atomic, never appended).
   - **No age install:** chezmoi's built-in age decrypts with `~/key.txt` when the `age` binary is absent.
4. **Apply.** Scripts live in `.chezmoiscripts/`, so they never land in `$HOME`.
   - Each `run_onchange_` script embeds a hash or the rendered list of its inputs, so it re-runs only when they change.
   - A script whose template renders to whitespace (e.g. the packages script when `sudo = false`) is skipped by chezmoi.

| Script / file | What it does |
|---|---|
| `run_onchange_before_10-packages.sh.tmpl` | Renders empty when `sudo = false`. Repo setup per pm: brew taps; dnf → RPM Fusion/Terra/COPRs/repo files; el → EPEL + CRB + COPRs that have EL chroots; apt → keyrings + sources; pacman → none. dnf4 vs dnf5 `addrepo` syntax is detected at runtime. Then **one** install command: `brew bundle --no-upgrade --file=-` (it upgrades by default; Brewfile from heredoc, incl. casks/mas if desktop), `sudo dnf install -y …`, `sudo apt-get install -y …`, `sudo pacman -S --needed --noconfirm …`, then `paru -S --needed` for AUR if paru exists. Flatpaks (Linux desktop) via `flatpak install --noninteractive flathub …`. All of these are no-ops for already-installed items. |
| `dot_config/mise/config.toml` | Tier 3, plain dotfile (it *is* the declarative list): python, node, go, ruby, perl, lua 5.1, … plus `cargo:` / `go:` / `npm:` tools. |
| `dot_config/mise/conf.d/fallbacks.toml.tmpl` | `{{ template "fallbacks" . }}`: one `"<fallback>" = "latest"` line for every tool the current host can't get from its pm (per the resolution rule, including every tool when `sudo = false`). Empty on hosts with no gaps. |
| `run_onchange_after_20-installers.sh.tmpl` | Tier 2: for each `[installers.<cmd>]`, `command -v <cmd> >/dev/null \|\| curl -fsSL <url> \| sh -s -- <args>`. Includes mise and rustup. |
| `run_onchange_after_30-mise.sh.tmpl` | Header comments `{{ include "dot_config/mise/config.toml" \| sha256sum }}` and `{{ includeTemplate "fallbacks" . \| sha256sum }}`, then `mise install`. The network is only used here. |
| `run_onchange_after_40-nvim-hosts.sh.tmpl` | Replaces `run_after_nvim.fish` and the nvim section of the old package script. Keyed on the mise config hash. Writes `~/.config/nvim/lua/options.lua` from `mise which python/node/go/ruby/perl`. Installs `pynvim`, the `neovim` npm package, `gem install neovim`, and `cpanm Neovim::Ext` (bootstrapping cpanm into mise perl if missing). Everything goes into mise's user-space runtimes: idempotent, no sudo, **no interactive prompts**. |
| `.chezmoiexternal.toml.tmpl` | Only Linux desktop Nerd Fonts: `type = "archive"` into `~/.local/share/fonts/<Name>` from a **pinned** nerd-fonts release URL (no API call, downloaded once). Replaces the curl/tar loop. A `run_onchange_after_` script runs `fc-cache` keyed on the font list. |
| `run_once_after_50-login-shell.sh.tmpl` | Renders empty when `sudo = false`. Adds fish to `/etc/shells` if missing; `chsh` only if it isn't already the login shell. |
| `run_onchange_after_60-macos.sh.tmpl` | darwin only: the contents of `.macos-settings.sh` + `.finder-defaults.sh` (embedded via `include`), plus a one-time Rosetta install. |
| `run_onchange_after_70-fish.fish.tmpl` | Replaces `dot_config/run_after_fish.fish` (fisher currently runs on **every** apply). Keyed on the hash of the fish-dots `fish_plugins` file. It lives in `.chezmoiscripts/` so it sorts *after* installers/mise; inside `dot_config/` it would run first. |

### 2. `.chezmoidata/packages.toml` schema

```toml
[tools.ripgrep]                      # same name on every pm
[tools.fd]
apt = "fd-find"                      # rename on one pm
[tools.kubectl]
brew = "kubernetes-cli"; dnf = "kubernetes-client"; apt = false
fallback = "aqua:kubernetes/kubectl"
[tools.sops]
brew = "sops"; pacman = "sops"       # dnf/el/apt unlisted -> fallback
fallback = "aqua:getsops/sops"
[tools.libyaml]                      # ruby build dep for mise ruby
brew = "libyaml"; dnf = "libyaml-devel"; apt = "libyaml-dev"; pacman = "libyaml"
[tools.iproute2mac]
only = ["brew"]                      # restrict to listed pms
[tools.ffmpeg]
el = false                           # el inherits dnf's value unless overridden
[tools.virt-manager]
desktop = true                       # desktop hosts only

[brew]    taps = [...]; casks = [...]; mas = [{ name = "...", id = 0 }]   # casks/mas desktop-only
[dnf]     repos = [...]; coprs = [...]                                    # + RPM Fusion/Terra
[el]      coprs = [...]                                                   # + EPEL/CRB
[apt]     repos = [{ name = "gh", url = "...", key = "..." }]
[pacman]  aur = [...]
[flatpak] apps = [...]               # linux desktop only
[fonts]   nerd = [...]               # linux desktop only (macOS uses font casks)
[installers.uv]   url = "https://astral.sh/uv/install.sh"
[installers.mise] url = "https://mise.run"
[installers.deno] url = "https://deno.land/install.sh"; args = "-y --no-modify-path"
```

**Resolution rule** for tool `T` on host (pm `P`, `desktop`, `sudo`), implemented once in `.chezmoitemplates/resolve`.
It prints `pkg <name>` / `mise <spec>` / `skip <tool>` lines that the packages script, `fallbacks.toml` and the warnings all filter.

1. If `T.only` exists and doesn't list `P` (literally: `el` is separate from `dnf`) → skip. If `T.desktop` and the host isn't a desktop → skip.
2. Look up `T[P]`. When `P = el` and there's no `el` key, use `T.dnf`. A missing key means the entry's own name.
3. If `sudo = false`, the lookup is `false`.
4. A string → install that package.
5. `false` → `T.fallback` via mise if set, otherwise skip with a warning.

Update `schemas.py` → regenerate `packages.schema.json` so taplo keeps validating the file (`#:schema` header stays).

**Migrating the data (builder does a first pass, Annie reviews):**
- Tools in both `brews` and `rpms` → `[tools]` (with renames where needed).
- macOS-only items → `only = ["brew"]` or `[brew]`.
- `-devel` libraries → per-pm names.
- Stable-CLI crates → `[tools]`. Dev crates, `gopkgs`, `node` and `bun` → mise config.
- `scripts` → `[installers]`.
- asdf list:
  - golang, nodejs, python, ruby, perl, lua 5.1, coursier, scala → mise.
  - kubectl, vault, helm, mkcert, lua-language-server, bat-extras, k2tf → `[tools]` with `fallback`.
- Add the mise ruby/python build deps to `[tools]` (openssl, libyaml, readline, zlib, libffi).
- Give every tool a `fallback` where aqua or GitHub has one, so no-sudo hosts get as much as possible.
- Duplicate entries (e.g. `asdf` and `php`, each listed twice) are dropped.

### 3. Removing asdf

- **Keep `.install-password-manager.sh` as a one-line stub** (`exec "$(dirname "$0")/.bootstrap.sh"`).
  Existing machines' generated configs still point to it until `chezmoi init` is re-run there.
  With no args, `.bootstrap.sh` hits the key-exists fast path. Remove the stub later.
- **Delete:** `dot_asdfrc`, `dot_asdfscripts/`, `.encryption.sh`, `.install-utils.fish` (unreferenced, uses conda),
  `.store`, `run_after_ssh.sh` (all comments), `run_after_nvim.fish`, `dot_config/run_after_fish.fish`, `run_onchange_install-packages.fish.tmpl`.
  Move `.macos-settings.sh` and `.finder-defaults.sh` content into the darwin script.
- **`.chezmoiremove`:** add `.asdfrc` and `.asdfscripts`. `~/.asdf` and `~/.tool-versions` are **not** auto-deleted; a manual step is documented below.
  mise reads `~/.tool-versions`, so warn about it.
- **fish-dots** (submodule, separate repo; commit there, then bump the submodule):
  - `config.fish`: drop the `ASDF_*` vars and shim path; add `command -q mise; and mise activate fish | source`.
  - Delete `functions/asdf-install.fish`.
  - `functions/nvim-options.fish` → use `mise which`.
  - `functions/update.fish`: `asdf` target → `mise` (`mise upgrade`).

### 4. Other repo hygiene

- `.chezmoiignore`: add `docs/` (the design spec is committed at `docs/superpowers/specs/2026-12-06-bootstrap-packages-design.md`).
- Don't use `chezmoi add` / `chezmoi edit` during the work: `autoCommit` + `autoPush` would push straight to main. Edit source files directly on a branch.

## Known constraints

- On a brand-new Mac, the first `git` call during clone triggers the Xcode CLT installer, so the one-liner may need re-running once CLT finishes.
  That's acceptable because every step is idempotent.
- mise's aqua/github backends use the GitHub API (60 req/hr unauthenticated), but only inside `mise install`. Set `GITHUB_TOKEN` if a big no-sudo install hits the limit.
- mise ruby compiles from source on first install (slow, needs the build deps above).

## Left to the builder

- Exact `brew`/`dnf`/`el`/`apt`/`pacman` package names and `fallback` specs (verified by the container check below).
- How 1Password's apt/dnf repo setup is written.
- Script internals and logging style.
- Whether bun globals go through mise's `npm:` backend with bun enabled.
- Which mise backend provides perl.

## Build order (branch `redesign-bootstrap`; never commit to main)

1. `.chezmoi.toml.tmpl` (pm/desktop/sudo, hook args), `.bootstrap.sh`, stub + deletions, `.gitmodules` → https, git `pushInsteadOf`.
2. New `packages.toml` schema + `pkglist`/`fallbacks` partials + `schemas.py`/schema regen; migrate the data.
3. Packages script, mise config + `conf.d/fallbacks.toml.tmpl` + mise script.
4. Installers, nvim-hosts, fonts external + fc-cache, login-shell, macOS defaults, fish fisher script.
5. asdf removal in this repo and in fish-dots (push to fish-dots only after Annie OKs it).
6. Commit the design spec under `docs/superpowers/specs/`.

## Verification

1. **Render everything:**
   - Make temp configs for `pm` ∈ {brew, dnf, el, apt, pacman} × `desktop` ∈ {true, false} × `sudo` ∈ {true, false}.
   - Run `chezmoi --config <tmp> execute-template < <file>` on every `.tmpl` and check it renders.
   - Run `shellcheck` on the rendered scripts.
   - Validate `packages.toml` against the schema with taplo.
2. **Package names exist (podman is available here):**
   - Render `pkglist` per pm, then run it in containers:
     - `fedora:latest`: `dnf install --assumeno`
     - `rockylinux:9`: same, after EPEL/CRB
     - `debian:stable` / `ubuntu:latest`: `apt-get install -s`
     - `archlinux`: `pacman -S --needed --print`
   - On macOS: `brew bundle check --file=-` / `brew info`.
   - Render `fallbacks` and run `mise install --dry-run` (or resolve each spec with `mise ls-remote`).
   - Fix every unknown name.
3. **Fresh bootstrap end to end:**
   - In Fedora, Rocky, Debian and Arch containers, run the real one-liner with `--branch redesign-bootstrap`.
   - Do one more Debian run as a **non-root user with no sudo** (answer `sudo = false`).
   - Annie does the interactive `op` sign-in (headless path).
   - Expect: repo + submodules cloned, `~/key.txt` written (mode 600), encrypted files decrypted, packages and mise tools/fallbacks installed.
     On the no-sudo run, the packages and login-shell scripts are skipped and the fallbacks are installed via mise.
4. **Idempotence:** run `chezmoi apply` a second time in the same container; no `run_onchange` script runs. Run `time chezmoi status`; the hook fast path adds under 50 ms.
5. **This Mac (migration):**
   - `brew upgrade chezmoi` (currently v2.47.4; latest is v2.74.2).
   - `chezmoi init` (re-generates config; asks only the new `sudo` prompt).
   - `chezmoi diff`, review, then `chezmoi apply` with Annie's go-ahead.
   - Then manually `brew uninstall asdf`, and remove `~/.asdf` and `~/.tool-versions` once mise works.

## Changes during implementation

Found while building and testing. Each one changes what the plan above says.

- **Fallbacks apply only where a key is `false`.** A missing key always means "same package name", so adding a fallback never moves a platform that does package the tool off its package manager.
- **`only` is literal.** `only = ["dnf"]` means Fedora only. The inherit-from-dnf rule made Rocky try Fedora-only extras.
- **The packages script is `run_onchange_after_10`, not `before`.** A bad package name can't block dotfiles from applying. It retries one package at a time after a failed transaction and warns at the end instead of failing.
- **Linux Nerd Fonts use a script (`run_onchange_after_15-fonts`), not `.chezmoiexternal`.** chezmoi decompresses `archive` externals on every command (14 large `.tar.xz` files).
- **chezmoi treats subdirectories of `external_` dirs as exact** (hard-coded in `readExternalDir`), so it deleted fisher's plugins and `nvim/lua/options.lua` on every apply. That's why both used to be `run_after`. Fixes:
  - `.chezmoiignore` gets `.config/nvim/lua/options.lua`.
  - fish-dots sets `fisher_path=~/.local/share/fisher`.
  - fish-dots vendors the Dracula theme, because fish only loads themes from `~/.config/fish/themes`.
- **deno moved to mise.** Its installer needs `unzip`, which bare no-sudo hosts may lack; mise unpacks the zip itself. (bun and pnpm had already moved.)
- **Newer Homebrew requires `brew trust --tap`** for third-party taps; the packages script trusts each tap before `brew bundle`.
- **`.chezmoi.toml.tmpl` reads `osRelease` fields with `get`.** Fedora has no `ID_LIKE`, and chezmoi errors on missing keys.
- **Prompt keys match the stored data keys** (`githubemail`, `fullname`). They didn't before, so every `chezmoi init` asked again.
- **Neovim providers point at the host scripts** (`neovim/bin/cli.js`, `neovim-ruby-host`), which is what Neovim expects, not at the node and ruby interpreters.

## Follow-ups (not done)

- **age post-quantum warning.** age 1.3+ prints it once per encrypted file on every command, from both the binary and chezmoi's built-in age. The fix is re-encrypting with a hybrid post-quantum key and storing that key in 1Password.
- **Remove `.install-password-manager.sh`** once every machine has re-run `chezmoi init`.
- **Pre-existing drift unrelated to this work:** `~/.config/lazygit/config.yml`, `~/.profile`, and nested submodules (`tpm/lib/tmux-test`, `wezterm-session-manager`).
