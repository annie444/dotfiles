#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.13"
# dependencies = [
#     "click",
#     "genson",
#     "pydantic",
#     "rich-click",
# ]
# ///
import json
import os

import rich_click as click
from typing import Any, Dict, List, Literal, Optional, Union
from pydantic import BaseModel, Field
from pydantic.config import ConfigDict


PackageManager = Literal["brew", "dnf", "el", "apt", "pacman"]
PkgName = Optional[Union[str, Literal[False]]]


def _pm_field(pm: str) -> Any:
    return Field(
        default=None,
        title=f"{pm}_package",
        description=f"Package name on {pm}, or false if {pm} doesn't package it (then `fallback` is used). Defaults to the entry name.",
    )


class Tool(BaseModel):
    """A tool installed by the system package manager (tier 1)."""

    model_config = ConfigDict(title="tool", extra="forbid")

    brew: PkgName = _pm_field("brew")
    dnf: PkgName = _pm_field("dnf")
    el: PkgName = Field(
        default=None,
        title="el_package",
        description="Package name on RHEL/Rocky/Alma, or false. Defaults to the dnf value.",
    )
    apt: PkgName = _pm_field("apt")
    pacman: PkgName = _pm_field("pacman")
    only: Optional[List[PackageManager]] = Field(
        default=None,
        title="only",
        description="Only install on these package managers (el is separate from dnf).",
    )
    desktop: bool = Field(
        default=False,
        title="desktop_only",
        description="Only install on desktop hosts (hosttype work or personal).",
    )
    fallback: Optional[str] = Field(
        default=None,
        title="mise_fallback",
        description="mise backend spec (e.g. aqua:getsops/sops) used where a package manager is false, and on hosts without sudo.",
    )


class MasApp(BaseModel):
    """A Mac App Store app installed with mas."""

    model_config = ConfigDict(title="mas_app", extra="forbid")

    name: str = Field(title="app_name", description="The app's name (see `mas search`).")
    id: int = Field(title="app_id", description="The app's App Store ID (see `mas search`).")


class Brew(BaseModel):
    """Homebrew extras. Cross-platform tools go in [tools]."""

    model_config = ConfigDict(title="brew", extra="forbid")

    taps: List[str] = Field(default=[], title="taps", description="Homebrew taps.")
    formulae: List[str] = Field(default=[], title="formulae", description="macOS-only formulae.")
    casks: List[str] = Field(default=[], title="casks", description="Casks (desktop hosts only).")
    mas: List[MasApp] = Field(default=[], title="mas_apps", description="App Store apps (desktop hosts only).")


class Rpm(BaseModel):
    """Extra repositories for dnf (Fedora) or el (RHEL family)."""

    model_config = ConfigDict(title="rpm_repos", extra="forbid")

    repos: List[str] = Field(default=[], title="repo_files", description="URLs of .repo files to add.")
    coprs: List[str] = Field(default=[], title="coprs", description="COPR repositories to enable (e.g. atim/lazygit).")


class AptRepo(BaseModel):
    """An extra apt repository."""

    model_config = ConfigDict(title="apt_repo", extra="forbid")

    name: str = Field(title="name", description="Used for the keyring and sources.list.d file names.")
    url: str = Field(title="url", description="Repository URL.")
    key: str = Field(title="key", description="Signing key URL (.asc = armored, anything else = binary).")
    suite: str = Field(default="stable", title="suite")
    components: str = Field(default="main", title="components")


class Apt(BaseModel):
    model_config = ConfigDict(title="apt", extra="forbid")

    repos: List[AptRepo] = Field(default=[], title="repos")


class Pacman(BaseModel):
    model_config = ConfigDict(title="pacman", extra="forbid")

    aur: List[str] = Field(default=[], title="aur", description="AUR packages, installed with paru when available.")


class Flatpak(BaseModel):
    model_config = ConfigDict(title="flatpak", extra="forbid")

    apps: List[str] = Field(default=[], title="apps", description="Flathub app IDs (Linux desktop hosts only).")


class Fonts(BaseModel):
    model_config = ConfigDict(title="fonts", extra="forbid")

    version: str = Field(title="nerd_fonts_version", description="Nerd Fonts release tag (e.g. v3.5.1).")
    nerd: List[str] = Field(default=[], title="nerd_fonts", description="Nerd Font archive names (Linux desktop hosts only).")


class Installer(BaseModel):
    """A self-installing tool (tier 2), keyed by the command it provides."""

    model_config = ConfigDict(title="installer", extra="forbid")

    url: str = Field(title="url", description="Installer script URL.")
    args: Optional[str] = Field(default=None, title="args", description="Arguments passed to the installer.")
    shell: Optional[str] = Field(default=None, title="shell", description="Shell to run it with (default sh).")


class Packages(BaseModel):
    """Everything chezmoi installs (.chezmoidata/packages.toml)."""

    model_config = ConfigDict(
        title="packages",
        extra="forbid",
        json_schema_extra={
            "$schema": "https://json-schema.org/draft/2020-12/schema",
            "$id": "https://raw.githubusercontent.com/annie444/dotfiles/main/packages.schema.json",
        },
    )

    tools: Dict[str, Tool] = Field(title="tools", description="System packages, one entry per tool.")
    brew: Brew = Brew()
    dnf: Rpm = Rpm()
    el: Rpm = Rpm()
    apt: Apt = Apt()
    pacman: Pacman = Pacman()
    flatpak: Flatpak = Flatpak()
    fonts: Fonts
    installers: Dict[str, Installer] = Field(default={}, title="installers")


class Files(object):
    def __init__(self, output: Optional[str] = None, pretty: bool = False):
        self.output = output
        self.pretty = pretty


pass_io = click.make_pass_decorator(Files, ensure=True)


@click.group(no_args_is_help=True, invoke_without_command=False)
@click.option(
    "--output",
    "-o",
    type=click.Path(
        file_okay=True,
        dir_okay=True,
        readable=True,
        writable=True,
        exists=False,
        resolve_path=True,
        allow_dash=True,
        path_type=str,
    ),
    default=None,
    help="The output directory to write the generated files to. If not specified, the files will be printed to stdout.",
)
@click.option(
    "--pretty",
    "-p",
    type=bool,
    is_flag=True,
    default=False,
    help="Whether to pretty print the JSON output.",
)
@pass_io
def main(io: Files, output: Optional[str] = None, pretty: bool = False) -> None:
    """Generate JSON schemas for chezmoi data files."""
    io.output = output
    io.pretty = pretty
    if output is not None:
        if not os.path.exists(os.path.dirname(output)):
            os.makedirs(os.path.dirname(output), exist_ok=True)
        if not (
            output.endswith("json")
            or output.endswith("jsonc")
            or output.endswith("schema")
        ):
            io.output = os.path.join(output, "packages.schema.json")


@main.command("packages")
@pass_io
def packages_schema(io: Files) -> None:
    """Generate the JSON schema for the Packages data."""
    pkgs_schema = Packages.model_json_schema(mode="validation")
    if io.output is not None:
        with click.open_file(filename=io.output, mode="w", encoding="utf-8") as f:
            if io.pretty:
                f.write(json.dumps(pkgs_schema, indent=2))
            else:
                f.write(json.dumps(pkgs_schema))
    else:
        if io.pretty:
            click.echo(json.dumps(pkgs_schema, indent=2))
        else:
            click.echo(json.dumps(pkgs_schema))


if __name__ == "__main__":
    main()
