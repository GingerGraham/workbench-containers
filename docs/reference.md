# Reference

Every function, alias, installer, setting and file this module provides. Functions link to the page that explains them. Installers are explained in the page for their topic, and k9s and lazydocker here.

## Functions

| Function | What it does | Explained in |
|---|---|---|
| `set-kubectl [-v <version>] [-l]` | Downloads a kubectl release, checks it, and makes `kubectl` run it. | [Kubernetes](kubernetes.md#set-kubectl) |
| `stack-new [<template>] [--name <name>] [--accept]` | Creates a stack from a template. | [Stacks](stacks.md#stack-new) |
| `stack-new --list` | Lists the templates. | [Stacks](stacks.md#stack-new) |
| `stack-import <folder\|compose-file> [--name <name>] [--link\|--move\|--copy] [--stop-timeout <seconds>] [--dry-run] [--yes]` | Brings your own Compose project in as a stack. | [Stacks](stacks.md#stack-import) |
| `stack-list` | Lists stacks, with where each came from and whether it runs. | [Stacks](stacks.md#stack-list) |
| `stack-info [<name>]` | Shows everything about one stack. | [Stacks](stacks.md#stack-info) |
| `stack-up [<name>] [compose up args...]` | Starts a stack in the background. | [Stacks](stacks.md#stack-up) |
| `stack-down [<name>] [compose down args...]` | Stops a stack and removes its containers and network. | [Stacks](stacks.md#stack-down) |
| `stack-logs [<name>] [compose logs args...]` | Shows a stack's logs. | [Stacks](stacks.md#stack-logs) |
| `stack-edit [<name>] [compose\|env\|override]` | Opens one of a stack's files in your editor, then checks it. | [Stacks](stacks.md#stack-edit) |
| `stack-compose [<name>] <compose args...>` | Runs any other Compose command for a stack. | [Stacks](stacks.md#stack-compose) |
| `stack-path [<name>]` | Prints a stack's folder. | [Stacks](stacks.md#stack-path) |
| `stack-rm <name> [--purge]` | Forgets a stack, and with `--purge` deletes its folder. | [Stacks](stacks.md#stack-rm) |
| `stack-help [<topic>\|<command>] [--full]` | Short help. `--full` shows the stacks guide. | [Stacks](stacks.md#stack-help) |
| `get-containers-functions` | Lists the functions and aliases this module defines. | |

`wb functions` shows everything above and lists the commands that are waiting for a tool.

## Aliases

A name is not defined as an alias when your shell already has an alias or function of that name. Yours is kept, and `wb status` lists what was left alone.

| Alias | Runs | Defined when |
|---|---|---|
| `d` | `docker` | A `docker` command is on `PATH`. |
| `dps` | `docker ps` | The same. |
| `dpsa` | `docker ps -a` | The same. |
| `di` | `docker images` | The same. |
| `drm` | `docker rm` | The same. |
| `drmi` | `docker rmi` | The same. |
| `dex` | `docker exec -it` | The same. |
| `dlog` | `docker logs` | The same. |
| `pd` | `podman` | `podman` is installed. |
| `pdps` | `podman ps` | The same. |
| `pdpsa` | `podman ps -a` | The same. |
| `pdi` | `podman images` | The same. |
| `docker` | `podman` | `podman` is installed and no `docker` command is. |
| `dc` | Your Compose tool | `DOCKER_COMPOSE_CMD` is set, or `docker-compose`, Docker's compose plugin or `podman-compose` is installed. |
| `k` | `kubectl` | Always. Listed as waiting for kubectl when it is not installed. |
| `kube-version` | The kubectl client version | Always. Listed as waiting for kubectl when it is not installed. |

How `dc` chooses, and what "a `docker` command" means, is in [Docker and Podman](engines.md#the-short-commands). `kube-version` is in [Kubernetes](kubernetes.md#k-and-kube-version).

## Installers

Run installers with `wb tools install <name>`. Running the command again upgrades the tool, and `wb tools upgrade <name>` does the same. `wb tools list --status` shows which are installed. [Commands](https://github.com/GingerGraham/workbench-core/blob/main/docs/guide/commands.md#wb-tools) in the core guide explains `wb tools`. On macOS, an installer that needs Homebrew stops without it, and names `wb tools install brew` when workbench-distro is installed.

"Checked" means the file is compared with a SHA-256 digest published by its project or by GitHub, and the installer stops if there is none to compare with. That proves the file arrived intact. It does not prove the project's release is trustworthy.

| Installer | Installs | Verification | Explained in |
|---|---|---|---|
| `docker` | Docker Engine, rootless, on Linux. Docker Desktop on macOS. | A pinned signing key for Docker's repository on Fedora, RHEL, Debian and Ubuntu. Arch uses its own packages. Homebrew on macOS. | [Docker and Podman](engines.md#installing-docker) |
| `podman` | Podman, `toolbox` and `podman-compose`. | Your distro's packages. Homebrew on macOS. | [Docker and Podman](engines.md#installing-podman) |
| `helm` | helm | **Checked** on Linux. Homebrew on macOS. | [Kubernetes](kubernetes.md#helm) |
| `kubectl` | The latest stable kubectl, with `set-kubectl -l` | **Checked** against the SHA-256 `dl.k8s.io` publishes. | [Kubernetes](kubernetes.md#wb-tools-install-kubectl) |
| `k9s` | k9s | **Checked** when downloaded. Otherwise your package manager. | [Below](#k9s-and-lazydocker) |
| `lazydocker` | lazydocker | **Checked** when downloaded. Otherwise your package manager. | [Below](#k9s-and-lazydocker) |

Packages that the `docker` and `podman` installers add are installed as root, through `sudo`, or `run0` where `sudo` is not available to you. Nothing else here runs as root, except the steps listed under [Installing Docker](engines.md#what-it-changes-on-linux).

### k9s and lazydocker

```sh
wb tools install k9s
wb tools install lazydocker
```

k9s is a terminal interface for a Kubernetes cluster. lazydocker is one for Docker and Podman. Running the same command again upgrades.

| Host | Route |
|---|---|
| macOS | Homebrew (`brew install`, or `brew upgrade` when it is outdated) |
| Arch | pacman, when the repositories have the package. Otherwise the upstream release. |
| Other Linux | The latest upstream release, into `~/.local/bin` |

The upstream release is **checked** against the SHA-256 GitHub publishes for it before it is unpacked. If GitHub publishes none for that file, nothing is installed. The release is for x86-64 or ARM, and needs `curl` and `tar`. Fedora, Debian and SUSE use the release even where a distro package exists, so every distro gets the same current version without a third-party repository. The release route needs no root.

A `k9s` or `lazydocker` already on your `PATH` that workbench did not install is left alone, with a message saying so. That covers a distro package on a host that uses the release route, a `mise` shim and `~/.cargo/bin`. A copy in `~/.local/bin` is workbench's own and is refreshed. On macOS, and on Linux with a package route, a copy from the package manager is workbench's own too.

On Linux, `wb tools install lazydocker` ends with the `podman.socket` offer described in [Docker and Podman](engines.md#docker-tools-on-a-podman-only-machine).

## Settings

Settings for this module go in `settings.sh` (`wb settings edit`). A setting that only one command reads can instead be put in front of that command, or exported.

| Name | Default | Effect | Where to set it |
|---|---|---|---|
| `WORKBENCH_CONTAINERS_DOCKER_HOST` | `auto` | `auto` lets workbench set `DOCKER_HOST` on a Podman-only machine. Any other value, such as `off`, stops it. See [Docker and Podman](engines.md#docker-tools-on-a-podman-only-machine). | `settings.sh` |
| `DOCKER_COMPOSE_CMD` | unset | The command `dc` runs. Read when the shell starts. See [Docker and Podman](engines.md#dc-compose-and-the-compose-tool). | `settings.sh` |
| `DOCKER_HOST` | unset | Where Docker tools find the engine. Workbench sets it only when it is unset. | Your environment, or `settings.sh` |
| `DOCKER_CONTEXT` | unset | If set, workbench does not set `DOCKER_HOST`. | Your environment |
| `DOCKER_CONFIG` | `~/.docker` | Where `dc` looks for Docker's compose plugin, in its `cli-plugins` folder. | Your environment |
| `WORKBENCH_STACKS_DIR` | `${XDG_DATA_HOME:-~/.local/share}/stacks` | The stacks folder. See [Stacks](stacks.md#settings). | `settings.sh` |
| `WORKBENCH_STACKS_COMPOSE` | unset | The Compose tool for new stacks. | `settings.sh` |
| `WORKBENCH_STACKS_SUBVOLUME` | unset | `yes` or `no` answers the btrfs subvolume question in advance. | `settings.sh` |
| `WORKBENCH_STACKS_NOCOW` | `1` | `0` skips `chattr +C` on a template's disk folder. | `settings.sh` |
| `VISUAL`, `EDITOR` | the first of `nano`, `vim`, `vi` | The editor `stack-edit` opens. `VISUAL` is read first. | Your environment |
| `XDG_CACHE_HOME` | `~/.cache` | Where the kubectl completion cache goes, in `workbench/completions/`. | Your environment |

### Variables the module sets

| Name | When | Value |
|---|---|---|
| `DOCKER_HOST` | The machine is Linux, `podman` is installed, Podman's user socket exists, nothing else is configured and no Docker daemon socket exists | `unix://$XDG_RUNTIME_DIR/podman/podman.sock` |

## Files

| File or folder | Who owns it | Does an update touch it? |
|---|---|---|
| The module's shell files | workbench, loaded at shell start | Yes. Do not edit them. |
| `~/.config/workbench/local/settings.sh` | You | No |
| `~/.local/share/stacks/` | You. Each stack's files are yours. | No. See [Stacks](stacks.md#what-a-stack-is). |
| `~/.local/bin/k8s/kubectl-<version>/`, `~/.local/bin/k8s/helm-<version>/` | The installers and `set-kubectl` | Only by running them again |
| `~/.local/bin/kubectl`, `~/.local/bin/helm` | Links the installers write. A kubectl that was a real file becomes `kubectl.old`. | Only by running them again |
| `~/.local/bin/k9s`, `~/.local/bin/lazydocker` | The installers, on the release route | Only by running them again |
| `~/.cache/workbench/completions/kubectl.<shell>.<version>.sh` | The module. Deleted when kubectl's version changes. | Regenerated. Safe to delete. |
| Docker's repository files, keys and your user's Docker service | The `docker` installer | See [Docker and Podman](engines.md#files-and-undoing-it) |

Removing the module (`wb remove containers`) does not uninstall anything the installers added, does not touch your stacks and does not touch your `settings.sh`.

## Related

- [Docker and Podman](engines.md), [Kubernetes](kubernetes.md) and [Stacks](stacks.md): the concepts behind these entries.
