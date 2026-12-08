# workbench-containers

Gets Docker or Podman, kubectl, helm, k9s and lazydocker onto a machine in a known, repeatable way, and gives you short commands for them. It also keeps Docker Compose projects, such as a Windows or macOS virtual machine, in one folder each, so you can start, stop and move them with a single command.

## Why use it

- You want containers without giving your user account root. `wb tools install docker` sets up Docker so the daemon runs as you, with no `docker` group and no system service.
- You use Podman on one machine and Docker on another, and want the same short commands on both. `docker`, `dc`, `d` and `pd` work out what is installed.
- Tools that expect a Docker daemon, such as lazydocker or testcontainers, still work on a Podman-only machine.
- You need a particular kubectl version for a cluster, and want to switch between versions without reinstalling. `set-kubectl` does this, and checks each download.
- You run a Windows or macOS virtual machine in a container, or any Compose project, and want its files and data in one place, with commands to start, stop, back up and remove it.

## Install

Needs [workbench-core](https://github.com/GingerGraham/workbench-core) only. Only the `full` bundle includes it, so most people add it with `wb add`.

```sh
wb add containers
```

New to workbench? Start with [Getting started](https://github.com/GingerGraham/workbench-core/blob/main/docs/guide/getting-started.md).

## Quick start

```sh
wb tools install docker       # rootless Docker, or: wb tools install podman
dps                           # list running containers, with Docker (pdps for Podman)
wb tools install kubectl      # the latest stable kubectl
set-kubectl -v 1.31.2         # or pin a version
k get pods                    # kubectl, shortened
stack-new windows             # a Windows VM from a template; stack-up starts it
wb functions                  # everything this module defines
```

## What it does

### Docker and Podman

`wb tools install docker` installs Docker Engine in rootless mode: the daemon runs as your user, and no container process has more rights than you do. `wb tools install podman` installs Podman, which needs no daemon at all. Short aliases (`d`, `dps`, `pd`, `pdps` and others) and `dc` for Compose are defined for whichever you have. When only Podman is installed, `docker` runs `podman`. See [Docker and Podman](docs/engines.md).

### Docker tools on a Podman-only machine

lazydocker, docker-compose and testcontainers look for a Docker daemon. On a machine with rootless Podman and no Docker, workbench points `DOCKER_HOST` at Podman's own Docker-compatible socket, once you have turned that socket on. See [Docker and Podman](docs/engines.md#docker-tools-on-a-podman-only-machine).

### Kubernetes tools

`set-kubectl` downloads a kubectl release, checks it, keeps it beside your other versions and points `kubectl` at it. `k` is `kubectl`, and kubectl tab completion is set up for bash and zsh. helm, k9s and lazydocker install the same way as everything else, with `wb tools install`. See [Kubernetes](docs/kubernetes.md).

### Stacks

A stack is one Compose project in one folder under `~/.local/share/stacks/`. `stack-new` creates one from a template (Windows or macOS), and `stack-import` brings in a project of your own. `stack-up`, `stack-down`, `stack-logs`, `stack-info` and the rest manage it. See [Stacks](docs/stacks.md) and [Stack templates](docs/stack-templates.md).

## Guides

| Page | Read it when | In the shell |
|---|---|---|
| [Docker and Podman](docs/engines.md) | You are choosing an engine, or want to know what the installers change on your system. | `wb module docs containers engines` |
| [Kubernetes](docs/kubernetes.md) | You need to pin kubectl, or install helm or k9s. | `wb module docs containers kubernetes` |
| [Stacks](docs/stacks.md) | You run Compose projects or virtual machines in containers. | `wb module docs containers stacks` |
| [Stack templates](docs/stack-templates.md) | You want to add a template of your own. | `wb module docs containers stack-templates` |
| [Reference](docs/reference.md) | You want every function, alias, installer, setting and file. | `wb module docs containers reference` |

## Works with

- [workbench-distro](https://github.com/GingerGraham/workbench-distro): on macOS, `wb tools install brew` installs Homebrew, which these installers use. Its [automatic updates](https://github.com/GingerGraham/workbench-distro/blob/main/docs/auto-updates.md) page says what an unattended update of a Docker package does and does not cover.
- [workbench-cloud](https://github.com/GingerGraham/workbench-cloud): its [AWS emulator](https://github.com/GingerGraham/workbench-cloud/blob/main/docs/aws-emulator.md) runs in Podman or Docker.

## Requirements

- Linux (Fedora and RHEL family, Debian and Ubuntu, Arch) or macOS. On any other Linux, the installers for `docker` and `podman` stop with a message, and the aliases and stacks still work with an engine you installed yourself.
- A systemd user session for rootless Docker, and for Podman's socket. Without one, the installer installs the packages and tells you what to run later.
- Stack templates for virtual machines need KVM, and `stack-new` checks before it creates anything.

## Working on this module

See [CONTRIBUTING.md](CONTRIBUTING.md), [CHANGELOG.md](CHANGELOG.md) and [SECURITY.md](SECURITY.md).
