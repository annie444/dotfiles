[default]
[private]
default:
    @just --list

fetch-main:
    git checkout main
    git pull
    just update-submodule dot_config/cheat/cheatsheets/external_community master
    just update-submodule dot_config/cheat/cheatsheets/external_personal
    just update-submodule dot_config/external_fish
    just update-submodule dot_config/external_nvim
    just update-submodule dot_config/external_rex-nvim
    just update-submodule dot_config/external_wezterm
    just update-submodule dot_tmux/plugins/external_tpm master
    cd dot_tmux/plugins/external_tpm && git fetch --tags --prune --prune-tags && git checkout v3.1.0

update-submodule path branch="main":
    cd {{ path }} && git switch {{ branch }} && git pull
