# Docker and Podman

This page covers the two container engines, what `wb tools install docker` and `wb tools install podman` change on your system, how the short commands choose between them, and how Docker tools find Podman. Read it before you install an engine, and when a Docker tool cannot find one.

## The problem

You want to run containers from your own account, and you want it to stay safe and repeatable. Installing Docker the usual way starts a background daemon that runs as root, and adds you to a `docker` group. Anyone in that group can start a container that mounts the whole disk, so the group is root access under another name.

You may also use Podman on one machine and Docker on another. You then type `docker` out of habit, or have scripts and tools that expect a Docker daemon, and they fail on the Podman machine.

This module installs both engines in their rootless form, and makes the short commands and Docker tools work on whichever you have.

## Concepts

### Docker and Podman

**Docker** has a **daemon**, a program that stays running in the background. The `docker` command only sends requests to it, over a **socket**, a file the two use to talk. The daemon starts and owns your containers.

**Podman** has no daemon. Each `podman` command starts the container itself, as you. Its commands are nearly the same as Docker's, so `podman ps` and `docker ps` mean the same.

### Rootless

An engine is **rootless** when everything runs as your own user. A container's "root" is really you, and the other users inside the container are mapped onto a block of extra user IDs that your account owns. These blocks are listed in `/etc/subuid` and `/etc/subgid`.

If a container is broken out of, the attacker has your rights and no more. There is also no `docker` group to add yourself to.

Podman is rootless by default. Docker is rootless only if you set it up that way, and `wb tools install docker` does.

A rootless engine has limits. It cannot publish a port below 1024 unless your system allows that (the `net.ipv4.ip_unprivileged_port_start` setting). Its images and containers belong to your user and are not shared with other accounts, or with a Docker daemon that runs as root.

### Which to choose

| | Docker (rootless) | Podman |
|---|---|---|
| Background daemon | Yes, a service of your user | No |
| Runs as | You | You |
| Same commands as Docker | Yes | Nearly all |
| Needs a systemd user session | Yes | No, except to turn on its socket |
| Best when | A tool or team expects Docker itself | You want fewer moving parts |

You can have both. The short commands work with either. See [the short commands](#the-short-commands).

## The short commands

The aliases are defined for whichever engine is installed. An alias that would replace one of your own aliases or functions is not defined, so yours is kept. `wb status` lists what was left alone, and `wb functions` lists the ones that are waiting for a tool.

| Alias | Runs | Defined when |
|---|---|---|
| `d` | `docker` | A `docker` command is installed |
| `dps` | `docker ps` | The same |
| `dpsa` | `docker ps -a` | The same |
| `di` | `docker images` | The same |
| `drm` | `docker rm` | The same |
| `drmi` | `docker rmi` | The same |
| `dex` | `docker exec -it` | The same |
| `dlog` | `docker logs` | The same |
| `pd` | `podman` | `podman` is installed |
| `pdps` | `podman ps` | The same |
| `pdpsa` | `podman ps -a` | The same |
| `pdi` | `podman images` | The same |
| `docker` | `podman` | `podman` is installed and no `docker` command is |
| `dc` | Your Compose tool | One is installed. See below. |

"A `docker` command" means a program called `docker` on your `PATH`. An alias called `docker`, including the one this module defines, does not count. The `docker` that `podman-docker` installs is a program, so it does count, and `d` and its relatives then run Podman.

```sh
dps               # running containers
dex web sh        # a shell in the container named web
pdpsa             # all Podman containers, running or not
```

### The `docker` alias

When Podman is installed and Docker is not, typing `docker` runs `podman`. This works only in your interactive shell. A script, a Makefile or another program that runs `docker` does not see an alias, and fails. For those, install `podman-docker`. See [podman-docker](#podman-docker).

### `dc`, Compose and the Compose tool

`dc` runs your Compose tool. It is chosen when the shell starts, in this order:

1. The command in `DOCKER_COMPOSE_CMD`, if you set it. Whatever it holds is used as it is.
2. `docker-compose`.
3. Docker's `docker compose` plugin, when a `docker` command is installed.
4. `podman-compose`.

A new shell is needed after you install or remove a Compose tool. The plugin is found by looking for its file in Docker's usual plugin folders, so starting a shell never runs Docker.

[Stacks](stacks.md) choose their own Compose tool, with Podman first, and record the choice per stack. `dc` and a stack can therefore use different tools on a machine that has both.

## Installing Docker

```sh
wb tools install docker
```

Running it again updates Docker.

### What it changes on Linux

It works on Fedora, RHEL and the distros built on them, on Debian, Ubuntu and their derivatives, and on Arch. Any other distro is refused with a message before anything is changed.

In order:

1. **podman-docker.** If the `podman-docker` package is installed, it conflicts with Docker, because both provide `/usr/bin/docker`. The installer asks `[y/N]` before removing it. With no terminal to ask on, or if you answer no, it stops and changes nothing.
2. **Docker's package repository.** Fedora and RHEL get `/etc/yum.repos.d/docker-ce-stable.repo` and a key file under `/etc/pki/rpm-gpg/`. Debian and Ubuntu get `/etc/apt/keyrings/docker.gpg` and `/etc/apt/sources.list.d/docker.list`. Ubuntu derivatives use Ubuntu's repository and codename. Rocky, Alma and CentOS Stream use Docker's `centos` repository. Arch uses its own repositories and adds nothing.
3. **Packages.** All as root.
   - Fedora and RHEL: `docker-ce`, `docker-ce-cli`, `containerd.io`, `docker-buildx-plugin`, `docker-compose-plugin`, `docker-ce-rootless-extras` and `shadow-utils`, then `fuse-overlayfs` if the distro has it. The repository is limited to the six Docker packages, so nothing else can come from it.
   - Debian and Ubuntu: the same six Docker packages, plus `uidmap` and `dbus-user-session`, after `apt-get update`.
   - Arch: `docker`, `docker-compose` and `docker-buildx`, then `rootlesskit`, `slirp4netns` and `fuse-overlayfs`.
4. **The system daemon is turned off.** The Docker packages start a root daemon. On a first install, the installer runs `systemctl disable --now docker.service docker.socket`, as root, and removes `/var/run/docker.sock`. That leaves no system `docker.service`, no `docker` group membership and no root daemon.
5. **The rootless daemon is set up, as you.**
   - If your user is missing from `/etc/subuid` or `/etc/subgid`, it adds a block of 65,536 IDs for each with `usermod`, as root, starting after the highest block already in use, or at 100000.
   - It runs `dockerd-rootless-setuptool.sh install`, Docker's own tool. That creates your per-user `docker.service` and a `rootless` Docker CLI context.
   - It runs `systemctl --user enable --now docker.service`.
   - It runs `loginctl enable-linger` for you, as root. **Linger** keeps your user services running after you log out and starts them at boot. If this fails, the daemon stops when you log out, and the installer warns.
   - It selects the `rootless` context, so `docker` talks to your daemon.

The installer refuses step 5 if you run it as root, and tells you to run `wb` as your own user.

Without a systemd user session, such as in a container, WSL2 without systemd or an ssh session that has none, steps 1 to 4 still run. Step 5 is skipped. The installer prints the command to finish later, from a login session: `dockerd-rootless-setuptool.sh install`.

### If Docker is already installed

When Docker itself is already installed, meaning a `docker` command whose version line starts `Docker version`, the installer treats it as an existing Docker. It updates the packages and the repository definition, and leaves the daemon alone. It does not turn a root daemon into a rootless one and does not turn the system daemon off. It prints `already installed — packages updated, existing daemon setup left alone`.

### How it is checked

On Fedora, RHEL, Debian and Ubuntu, the repository's signing key is pinned. The installer downloads Docker's key, keeps only a key with the fingerprint stored in this module, and lets your package manager trust nothing else for that repository. Docker signs its deb and rpm repositories with different keys, so there are two fingerprints. They were read from the keys Docker serves, and have not been checked against Docker's own documentation. If Docker replaces a key, the install stops until this module is updated.

The packages then come from your package manager, which verifies each one with that key. Signatures on the repository's metadata are not checked, only on the packages. On Arch, your own pacman keys apply.

### On macOS

It installs Docker Desktop, with Homebrew (`brew install --cask docker`, or `brew upgrade --cask docker`). Open Docker Desktop once to finish setup and start the engine. Without Homebrew, the installer stops. If workbench-distro is installed, it names `wb tools install brew`.

### Updating

Run `wb tools install docker` again. On Debian and Ubuntu, unattended upgrades never include Docker's repository. On Fedora and RHEL, `dnf` updates every enabled repository, Docker's included. See [Automatic updates](https://github.com/GingerGraham/workbench-distro/blob/main/docs/auto-updates.md) in workbench-distro.

## Installing Podman

```sh
wb tools install podman
```

On Linux, it installs the distro's own `podman` package, as root. Then it adds two more, and warns and carries on if a distro lacks one:

- `toolbox`, or `podman-toolbox` on Debian and Ubuntu, which gives you a command-line environment in a container for development.
- `podman-compose`.

Fedora and RHEL, Debian and Ubuntu and Arch are supported. Any other distro is refused. Debian runs `apt-get update` first.

Then two questions, each asked only on a terminal and answered no by default:

- **podman-docker.** If there is no `docker` command at all, it asks whether to install `podman-docker`. See [podman-docker](#podman-docker).
- **podman.socket.** It offers to turn on Podman's Docker-compatible socket. See [Docker tools on a Podman-only machine](#docker-tools-on-a-podman-only-machine).

If you list both engines, `wb tools install docker podman`, Docker goes in first, so Podman's question about `podman-docker` never comes up.

On macOS, it installs `podman` and `podman-compose` with Homebrew. Podman runs containers in a virtual machine there, which the installer does not create. Run `podman machine init && podman machine start` once.

Podman is installed from your distro's repository. Nothing else is downloaded.

## podman-docker

`podman-docker` is a distro package that installs a `docker` command which runs Podman. Unlike the `docker` alias, scripts and other programs see it.

It conflicts with real Docker, because both own `/usr/bin/docker`. That is why `wb tools install docker` offers to remove it, and `wb tools install podman` offers to add it only when no `docker` command exists. The installers tell the two apart by what `docker --version` prints, so `podman-docker` is never taken for an existing Docker.

## Docker tools on a Podman-only machine

lazydocker, docker-compose, testcontainers and other Docker clients look for a daemon at `/var/run/docker.sock`, or at the place `DOCKER_HOST` names. On a machine with rootless Podman and no Docker, they find nothing. Podman serves the same API on `$XDG_RUNTIME_DIR/podman/podman.sock` once your user's `podman.socket` is on.

Workbench sets `DOCKER_HOST=unix://$XDG_RUNTIME_DIR/podman/podman.sock` when all of these are true when the shell starts:

- The machine is Linux. On macOS, `podman machine` handles this.
- `podman` is installed and that socket exists.
- `DOCKER_HOST` and `DOCKER_CONTEXT` are both unset. A value of your own, from `settings.sh` or the environment, always wins.
- No Docker daemon socket exists: not `/var/run/docker.sock`, `/run/docker.sock` or `$XDG_RUNTIME_DIR/docker.sock` (rootless Docker). A link from one of those into Podman's own socket, which `podman-docker` creates, is not a Docker daemon.

While the socket is missing, nothing is set, so tools behave as they did before.

To turn the socket on, `wb tools install podman` and `wb tools install lazydocker` offer to run:

```sh
systemctl --user enable --now podman.socket
```

They ask only on a terminal, only on Linux, and only when Podman is installed, you are not root, no Docker daemon socket exists and the socket is not already on. Without a systemd user session they print the command instead. Open a new shell afterwards, because `DOCKER_HOST` is set when the shell starts.

To stop workbench setting `DOCKER_HOST`, put this in `settings.sh` (`wb settings edit`):

```sh
WORKBENCH_CONTAINERS_DOCKER_HOST=off
```

Any value other than `auto` has the same effect.

## Files and undoing it

| What | Where | Created by |
|---|---|---|
| Docker repository (Fedora, RHEL) | `/etc/yum.repos.d/docker-ce-stable.repo`, a key file under `/etc/pki/rpm-gpg/` | `docker`, rewritten on each run |
| Docker repository (Debian, Ubuntu) | `/etc/apt/keyrings/docker.gpg`, `/etc/apt/sources.list.d/docker.list` | `docker`, rewritten on each run |
| Subordinate ID blocks | `/etc/subuid`, `/etc/subgid` | `docker`, only if your user had none |
| Your Docker service and context | Your user's systemd units, and a `rootless` Docker context | Docker's own setup tool |
| Linger | systemd's record for your user | `docker` |
| Your images and containers | Under your home folder, in Docker's data folder | Docker |

Nothing here is removed by `wb remove containers`, which stops using the module and leaves the engines installed.

To undo rootless Docker, in this order:

```sh
systemctl --user disable --now docker.service
dockerd-rootless-setuptool.sh uninstall
sudo loginctl disable-linger "$USER"
```

Then remove the packages with your package manager, and delete the repository files above. Your images stay in `~/.local/share/docker` until you delete that folder. Add the `/etc/subuid` and `/etc/subgid` lines to the list if you want them gone too. Leave them if another tool uses them.

To undo the `DOCKER_HOST` setting, use `WORKBENCH_CONTAINERS_DOCKER_HOST=off`, or turn the socket off with `systemctl --user disable --now podman.socket`.

## Related

- [Reference](reference.md): every alias, installer and setting in this module.
- [Stacks](stacks.md): Compose projects, and virtual machines in containers.
- [Kubernetes](kubernetes.md): kubectl, helm and k9s.
- [Automatic updates](https://github.com/GingerGraham/workbench-distro/blob/main/docs/auto-updates.md) in workbench-distro: what an unattended update covers.
- [AWS emulator](https://github.com/GingerGraham/workbench-cloud/blob/main/docs/aws-emulator.md) in workbench-cloud: runs in Podman or Docker.
