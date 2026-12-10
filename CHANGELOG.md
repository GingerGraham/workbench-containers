# Changelog

All notable changes to `workbench-containers` are documented here.

## [Unreleased]

## [0.9.2] - 2026-12-10

### Fixed

- Opening a shell no longer makes the distro offer to install `kubectl` when it isn't installed (Fedora's PackageKit prompt).

## [0.9.1] - 2026-12-08

### Changed

- Updating documentation

## [0.9.0] - 2026-12-02

### Added

- **`wb tools install k9s` and `wb tools install lazydocker`.**
  macOS uses Homebrew and Arch uses pacman when the repositories have the
  package. Any other Linux gets the latest upstream release in `~/.local/bin`,
  checked against the SHA-256 GitHub publishes for it; with none published,
  nothing is installed. A copy of either tool on your PATH that workbench did
  not install is left alone.
- **`DOCKER_HOST` on a host with rootless podman and no Docker.** Docker-API
  tools (lazydocker, docker-compose, testcontainers) now find podman through
  its user socket. It is set only when the socket exists, no Docker daemon
  socket exists, and neither `DOCKER_HOST` nor `DOCKER_CONTEXT` is set. A link
  from `/run/docker.sock` to podman, from the `podman-docker` package, is not a
  Docker daemon. `WORKBENCH_CONTAINERS_DOCKER_HOST=off` switches it off.
- **`wb tools install podman` and `wb tools install lazydocker` offer to enable
  `podman.socket`** for your user, on Linux, when podman has no Docker daemon
  beside it. They ask only with a terminal; otherwise they print the command.

## [0.8.1] - 2026-11-29

### Changed

- **`install-helm`, `install-podman` and `install-docker` on a Mac without Homebrew
  now say how to get it.** The stop used to read only "brew is required on
  macOS". On a host that has workbench-distro it now names `wb tools install
  brew`; anywhere else it links https://brew.sh.

## [0.8.0] - 2026-11-27

### Added

- **A macOS template** (dockur/macos): `stack-new macos`, or `stack-new mac`.
  It needs KVM and a CPU with AVX2, and asks you to accept Apple's licence
  before it creates anything (`--accept` without a terminal). You install
  macOS yourself in the web viewer; `stack-help templates macos` walks
  through it. Reach it through the web viewer or VNC. The compose file
  points at https://github.com/dockur/macos for every other option.

## [0.7.0] - 2026-11-26

### Added

- **Tab completion for every stack command**, in bash and zsh: stack names,
  templates (with descriptions in zsh), `stack-edit`'s files, compose
  commands for `stack-compose`, file names for `stack-import`, and every
  option. It needs a workbench-core with Core API 1.13; with an older core
  the commands still work, without completion.
- **The name can be left out** of `stack-up`, `stack-down`, `stack-logs`,
  `stack-path`, `stack-info`, `stack-edit` and `stack-compose`: with one
  stack it's used, and with several you choose from a numbered list.
  `stack-rm` still needs the name.
- **`stack-info`**: a stack's folder, origin, state, ports and URLs, login,
  stop timeout, requirements, size and named volumes.
- **`stack-edit`**: opens the stack's compose file, `.env` or override file
  in your editor (`VISUAL`, `EDITOR`, then nano/vim/vi), checks the result
  with compose, and offers another edit if compose can't read it.
- **`stack-help`**: an overview, `stack-help import` (a walkthrough),
  `stack-help templates`, help on any command, and `stack-help --full` for
  the full guide.
- **`stack-new`** offers a template menu when you don't name one, accepts
  short names (`stack-new win`), and suggests a free stack name
  (`windows-2`) instead of failing.
- **`stack-import`** asks whether to link, move or copy; shows what it is
  about to do and asks first (`--yes` skips that, `--dry-run` only shows);
  and gives a stack the compose file's `stop_grace_period` as its stop
  timeout (`--stop-timeout` sets another), so `stack-down` doesn't kill a VM
  after 10 seconds.
- **Template keys** for the coming macOS template: `ALIASES`, `REQUIRES`
  lists (`kvm avx2`), `ACCEPT` for licences (with `--accept`),
  `ACCEPT_VENDOR_CHECK`, `DISK_VAR` (a free-space warning) and a
  `help.txt` per template.
- **Docs**: `docs/stacks.md`, the full guide, and `docs/stack-templates.md`,
  the template contract. The README's Stacks section is now a short
  overview.

### Changed

- **Breaking: `stack-add` is now `stack-import`.** There's no old name to
  fall back on; use `stack-import` in scripts.

### Fixed

- **Compose override files are used.** The stack commands pass `-f` to
  compose, which stops compose reading `compose.override.yaml` (or
  `docker-compose.override.yml`) on its own, so an imported project's
  override file was ignored. It's now passed too.

## [0.6.1] - 2026-11-25

### Fixed

- **The `stack-*` functions no longer set off direnv in zsh.** zsh runs its
  `cd` hooks inside subshells too, so every stack command that entered a
  stack folder ran direnv's hook, which reported the stack's `.env` as
  blocked. The functions now enter stack folders without running the
  shell's `cd` hooks (zoxide's no longer records them either). bash was
  never affected. Don't `direnv allow` a stack folder: it would export the
  stack's password into your shell.

## [0.6.0] - 2026-11-25

### Added

- **Compose stacks: `stack-new`, `stack-add`, `stack-list`, `stack-up`,
  `stack-down`, `stack-logs`, `stack-compose`, `stack-path` and `stack-rm`.**
  One folder per compose project under `~/.local/share/stacks/`
  (`WORKBENCH_STACKS_DIR` overrides it), with the compose file and the
  project's data together, so a stack runs the same from `stack-up`, from a
  hand-run `compose up` in its folder, or on another machine. `stack-new
  windows` creates a dockur/windows stack: Windows in a KVM virtual machine,
  with user-mode networking, ports on `127.0.0.1`, a random password in a
  mode 0600 `.env`, and `chattr +C` on the disk folder on btrfs.
  `stack-add` brings a project you already have in, linked by default. The
  stack functions use a stack's `.env` ahead of the same name exported in
  your shell, and say so when they do. See the README's Stacks section. Needs
  workbench-core 2.32.1 or later (`core_api: ">=1.12 <2.0"`); `wb update core`
  first.

## [0.5.1] - 2026-11-22

### Fixed

- **The Docker, Podman, `docker` (-> Podman), `dc` and `k` aliases no longer replace an alias or function you already
  have.** They are now defined through workbench-core's
  `workbench_alias_define`. When your shell already uses a name, yours is
  kept and workbench's isn't defined; the first interactive shell says so
  once, and `wb status` lists it. Before, an alias here could silently
  replace a function of the same name, and made `bashsource` fail with
  `syntax error near unexpected token '('` when a file of yours
  re-defined that function. Same names and values when nothing is in the
  way. Needs workbench-core 2.30.0 or later (`core_api: ">=1.10 <2.0"`);
  `wb update core` first.

## [0.5.0] - 2026-11-21

### Added

- **`wb tools install docker` and `wb tools install podman`
  (workbench-containers#2).** Fedora/RHEL, Debian/Ubuntu, Arch and macOS.
  Docker on Linux is rootless: Docker CE from Docker's own repository (key
  pinned, workbench-core D79) or Arch's packages, then
  `dockerd-rootless-setuptool.sh`, a per-user service, linger and the
  `rootless` CLI context, with no system daemon and no `docker` group. On
  macOS it installs Docker Desktop. It asks before removing a conflicting
  `podman-docker`. Podman installs `toolbox` and `podman-compose` with it, and
  offers `podman-docker` when no `docker` command exists. `installed-docker`
  tells the real Docker CLI from the `podman-docker` shim, so
  `wb tools upgrade` only touches a real install.
- **`dc` finds the `docker compose` plugin.** Order is `DOCKER_COMPOSE_CMD`,
  `docker-compose`, the plugin (real `docker` binary only), `podman-compose`.
  The plugin is detected by its file, so shell start-up does not run docker.
- The docker aliases' "needs docker" listing now says
  `install: wb tools install docker`.

### Fixed

- **kubectl completion in zsh survives a later `compinit`
  (workbench-containers#28).** Without workbench-shell, this module runs
  `compinit` itself so kubectl's completion can register. A plain `compinit`
  in your own `.zshrc` after this module then reset zsh's completion table and
  dropped it, so `kubectl <TAB>` completed nothing. A one-shot hook now
  registers it again before the first prompt. The other orders (your
  `compinit` first, or none at all) already worked. New
  `tests/check-kubectl-completion.sh` covers all three in a real interactive
  zsh.

### Changed

- **Agent and contributor guidance covers the stale-base CHANGELOG trap
  (workbench-core D115).** `AGENTS.md`, `.github/copilot-instructions.md`,
  `CONTRIBUTING.md`, the PR template and the conventional-commits skill
  checklist now say to check, before opening a PR and before any later
  push, that a release which landed on `main` since you branched hasn't
  left your `[Unreleased]` entry inside the released section, and to look
  at the Release run after merging.

## [0.4.1] - 2026-11-12

### Fixed

- **No more host aliases inside module code (workbench-core D110).**
  `shell/installers.sh` resolved its own directory with a bare `cd`, so a
  host `cd` alias or function left the path wrong and `install-kubectl`
  could not find `kubernetes.sh`; `set-kubectl` moved an existing kubectl
  aside with a bare `mv`. They are now `builtin cd` and `command mv`. Adds
  `tests/check-no-bare-cd.sh` and `tests/check-cd-wrapper.sh` to keep it
  that way.

### Changed

- **Bug report template asks for OS family and environment separately.**
  The single "Platform" dropdown is replaced by an "Operating system"
  dropdown (Fedora/RHEL, Debian/Ubuntu, Arch, SUSE, other Linux, macOS),
  an optional distribution and version field, and an "Environment"
  dropdown (directly on the OS, container, or WSL2), so a report says
  which distro it ran on and whether that was WSL2 or a container.

## [0.4.0] - 2026-10-27

### Added

- **`wb tools install kubectl`.** A new `install-kubectl` installer runs
  `set-kubectl -l`: the latest stable kubectl, SHA-256 verified, linked at
  `~/.local/bin/kubectl`. `k` and `kube-version` are now listed only when
  `kubectl` exists, and the listing names that installer.

### Changed

- **`dc` is chosen when the shell starts**: `DOCKER_COMPOSE_CMD` if set,
  otherwise `docker-compose`, otherwise `podman-compose`. Previously it
  always ran `docker-compose` unless `DOCKER_COMPOSE_CMD` was set, even on a
  host with only `podman-compose`. Change `DOCKER_COMPOSE_CMD` in a new shell
  (or reload) for it to take effect.

### Fixed

- **zsh with kubectl installed no longer prints `command not found:
  compdef` at start.** The cached kubectl completion is sourced only after
  zsh's completion system is initialised, with the same guard
  workbench-core uses for `wb`'s own completions.

- **The Docker aliases need a real `docker` binary.** On a podman-only host,
  this module's own `docker=podman` alias made `command -v docker` true in
  zsh (and interactive bash), so `d`, `dps`, `dpsa`, `di`, `drm`, `drmi`,
  `dex` and `dlog` were listed and, on reload, defined. They now check for
  the binary, ignoring aliases, and so does the `docker=podman` alias itself.
  Each declaration says what it needs, so `wb functions` gives a reason for
  every hidden name.
- **`set-kubectl` called twice in one shell used the first version.** It now
  keeps its own `OPTIND`, so a second `set-kubectl -v <version>` parses its
  options.
- **`set-kubectl` no longer removes or renames a kubectl outside
  `~/.local/bin`.** It used to `rm` (if a symlink) or `mv` aside whichever
  kubectl came first on `PATH`, including Homebrew's or a distro package's.
  It now replaces only `~/.local/bin/kubectl`, checks that the link was
  made, and warns if another kubectl still comes first on `PATH`.

- **`get-containers-functions` lists names in zsh.** The hand-written getter
  read `${BASH_SOURCE[0]}` inside the function, which zsh doesn't set, so in
  zsh it printed `(none)`. It is deleted; workbench-core now generates the
  getter from `register.getters[]` (core D89), reading the module's
  registered files in bash and zsh alike. The listing's headers now read
  `Docker/Podman/Kubernetes helpers — functions:` / `— aliases:` (the
  manifest label), and the getter no longer lists itself. `workbench.yml`'s
  `core_api` floor rises to `>=1.8 <2.0`.
- README: `install-helm` is run with `wb tools install helm` (or
  `wb tools upgrade helm`), not the removed `wb tools update`.

## [0.3.1] - 2026-09-25

### Fixed

- **Helm installed from a verified release tarball, not `get-helm-3` from
  helm's `main` branch** (security review M3). `_helm-install-linux` now
  downloads `get.helm.sh`'s official `helm-v<version>-linux-<arch>.tar.gz`
  and verifies it against the published `.sha256sum` via workbench-core's
  `_wb_fetch_verified` (`CORE_API_VERSION` 1.4) before installing — refusing
  to proceed on a hash mismatch, rather than silently skipping verification
  when `openssl` was missing. Installs the requested version into
  `~/.local/bin/k8s/helm-<version>` (previously `/usr/local/bin` via `sudo`,
  and the wrong version — the old script ignored the version it was given).
  No longer `cd`s the caller's interactive shell. `install-helm`'s latest-version
  lookup now fails loudly (`curl -fsS`) instead of silently on an HTTP error.
  Requires `workbench.yml`'s `core_api` floor raised to `>=1.4 <2.0`.
  `install-helm`'s latest-version lookup now checks `curl`'s own exit
  status directly (rather than a `curl | grep | sed` pipeline's last-command
  status, which stayed 0 even when `curl` failed), and `_helm-install-linux`
  now checks the `install`/`ln` steps instead of reporting success
  regardless of whether the binary actually landed.
- **`set-kubectl` fails on HTTP errors and verifies its download** (security
  review M3). Previously downloaded with `curl -sSL` and no `--fail`, so a
  404/5xx error body was saved as `kubectl` and made executable — and once
  saved, the `[[ ! -f ]]` guard meant it was never replaced on a later
  attempt. Now downloads via workbench-core's `_wb_fetch_verified`
  (`CORE_API_VERSION` 1.4), verified against `dl.k8s.io`'s published
  `.sha256`, and refuses to leave a non-executable file in place. Also adds
  a sanity check (`kubectl version --client`) after download, removing the
  file and asking the user to re-run if it fails — this catches a bad file
  left behind by the pre-fix version on an existing host, which the
  existing executable-bit check alone can't detect. The "latest" lookup
  moves off the legacy `storage.googleapis.com/kubernetes-release` bucket
  to `dl.k8s.io` and now fails loudly on an HTTP error instead of silently.

## [0.3.0] - 2026-09-23

### Added

- **Manual `workflow_dispatch` release override.** `release.yml` now
  accepts a `bump_type` (patch/minor/major) input to force a release
  through `workbench-core`'s reusable `module-release.yml`, regardless of
  what Conventional Commits since the last tag would compute — a floor,
  never a downgrade of a higher severity already pending. Manual dispatch
  only runs from `main`. See `workbench-core`'s `docs/decisions-log.md` D67.

## [0.2.1] - 2026-09-16

### Fixed

- **Docker/Podman alias listings gated on tool availability** —
  `get-containers-functions` (and `wb functions`) no longer list the
  `d`/`dps`/`dpsa`/`di`/`drm`/`drmi`/`dex`/`dlog` docker aliases or the
  `pd`/`pdps`/`pdpsa`/`pdi` podman aliases on a host missing the
  corresponding tool — each set is only ever defined inside its own
  `command -v` guard in `shell/containers.sh`, but the listing's
  static-grep view couldn't see that runtime guard until now. Declared
  via `_wb_declare_availability` (`workbench-core`'s
  `docs/module-authoring.md` "Declaring function availability" once
  that PR lands). The docker-vs-podman backend-selection aliases
  (`docker` shim, `dc` compose) are unaffected — they already work
  with either tool.

### Added

- **Agent-instruction files** (`AGENTS.md`, `CLAUDE.md`,
  `.github/copilot-instructions.md`,
  `.claude/skills/conventional-commits/SKILL.md`) — ports
  `workbench-core`'s D32 agent-instruction topology to this repo. See
  `workbench-core`'s `docs/decisions-log.md` D58.
- **Repo governance files** (`.github/PULL_REQUEST_TEMPLATE.md`,
  `.github/ISSUE_TEMPLATE/{bug_report,feature_request,config}.yml`,
  `.github/CODEOWNERS`, `CONTRIBUTING.md`, `SECURITY.md`) — ports
  `workbench-core`'s D31 governance-file topology to this repo,
  piloted on `workbench-git` first. See `workbench-core`'s
  `docs/decisions-log.md` D60.

## [0.2.0] - 2026-09-09

### Added

- Added `installed-helm` — reports install status to `wb tools upgrade`/
  `wb tools list --status` (workbench-core §12 D43).

## [0.1.0] - 2026-09-09

### Added

- Initial decomposition from `workbench-precursor` (Wave C): Docker/Podman
  aliases, `k`/`kube-version`/`set-kubectl`, kubectl shell completions, and
  `install-helm`, split out of the precursor's grab-bag `installers-iac.sh`
  (Helm is grouped here rather than `workbench-iac` since it operates
  specifically on Kubernetes clusters).

### Fixed

- `set-kubectl` hardcoded `amd64` in its download URL, silently producing
  a non-executable binary on arm64. Now resolves the correct architecture
  from `WORKBENCH_ARCH` (Core API platform fact).

### Changed

- `WORKBENCH_OS`/`WORKBENCH_ARCH`/`WORKBENCH_SHELL` replace
  `DOTFILES_OS`/`DOTFILES_SHELL`.
