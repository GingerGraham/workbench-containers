#!/usr/bin/env bash
# shell/installers.sh — workbench-containers
# install-helm and its per-distro helpers. Ported from
# workbench-precursor's lazy/installers-iac.sh (the Helm slice — grouped
# here rather than workbench-iac since Helm operates specifically on
# Kubernetes clusters, per the module map §3), plus install-kubectl, a
# wrapper over set-kubectl in shell/kubernetes.sh. install-docker and
# install-podman are new to this module (not in the precursor); see the
# "Docker and Podman" section near the end of this file. install-k9s and
# install-lazydocker (workbench-core D139) are in the last section.
#
# WORKBENCH_OS is a workbench-core Core API platform fact
# (contracts/core-api.md), replacing the precursor's DOTFILES_OS.

# _containers_brew_missing — the stop message for a macOS install
# that needs Homebrew. `wb tools install brew` comes from workbench-distro
# (workbench-core D134), so it is named only on a host that has it; anywhere
# else the message links Homebrew. workbench_tools_lookup is core's own tool
# registry lookup, and is absent when this file is sourced outside `wb tools`.
_containers_brew_missing() {
    if command -v workbench_tools_lookup &>/dev/null && workbench_tools_lookup brew &>/dev/null; then
        log_error "brew is required on macOS. Install it with: wb tools install brew"
    else
        log_error "brew is required on macOS. Install Homebrew from https://brew.sh, then run this again."
    fi
}

_helm-install-linux() {
    local helm_version="$1" arch asset url tmp_dir
    case "${WORKBENCH_ARCH}" in
        x86_64|amd64)  arch="amd64" ;;
        aarch64|arm64) arch="arm64" ;;
        *) log_error "helm: unsupported architecture ${WORKBENCH_ARCH}"; return 1 ;;
    esac

    # Official release tarball, verified against its published .sha256sum —
    # replaces get-helm-3 from helm's main branch, which skipped verification
    # when openssl was missing (security review M3). User-level install; no
    # sudo, no cd in the caller's shell.
    asset="helm-v${helm_version}-linux-${arch}.tar.gz"
    url="https://get.helm.sh/${asset}"
    local helm_dir="${HOME}/.local/bin/k8s/helm-${helm_version}"

    log_info "Installing helm ${helm_version}..."
    tmp_dir="$(mktemp -d)" || return 1
    _wb_fetch_verified "${url}" "${tmp_dir}/${asset}" "hashfile:${url}.sha256sum" \
        || { rm -rf "${tmp_dir}"; return 1; }
    tar -xzf "${tmp_dir}/${asset}" -C "${tmp_dir}" \
        || { log_error "helm: failed to extract ${asset}"; rm -rf "${tmp_dir}"; return 1; }
    [[ -f "${tmp_dir}/linux-${arch}/helm" ]] \
        || { log_error "helm: binary not found in ${asset}"; rm -rf "${tmp_dir}"; return 1; }

    mkdir -p "${helm_dir}"
    install -m 755 "${tmp_dir}/linux-${arch}/helm" "${helm_dir}/helm" \
        || { log_error "helm: failed to install binary into ${helm_dir}"; rm -rf "${tmp_dir}"; return 1; }
    rm -rf "${tmp_dir}"
    ln -sf "${helm_dir}/helm" "${HOME}/.local/bin/helm" \
        || { log_error "helm: failed to symlink helm into ${HOME}/.local/bin"; return 1; }

    if [[ -x /usr/local/bin/helm ]]; then
        log_warn "helm: an older root-installed /usr/local/bin/helm exists (from the previous install method). Remove it with: sudo rm /usr/local/bin/helm"
    fi
    command -v helm &>/dev/null && log_info "Helm ${helm_version} installed"
}

_helm-install-mac() {
    command -v brew &>/dev/null || { _containers_brew_missing; return 1; }
    if command -v helm &>/dev/null; then
        brew upgrade helm
    else
        brew install helm
    fi
}

install-helm() {
    local helm_version
    local latest_json
    latest_json="$(curl -fsS https://api.github.com/repos/helm/helm/releases/latest)" \
        || { log_error "Could not query the latest helm release"; return 1; }
    helm_version="$(echo "${latest_json}" | grep '"tag_name":' | sed -E 's/.+"v([^"]+)".+/\1/')"
    [[ -z "${helm_version}" ]] && { log_error "Could not determine helm version"; return 1; }

    if command -v helm &>/dev/null; then
        local current
        current="$(helm version --short | sed -r 's/v([0-9]+\.[0-9]+\.[0-9]+).*/\1/')"
        [[ "${current}" == "${helm_version}" ]] && { log_info "Helm ${helm_version} already installed"; return 0; }
    fi

    case "${WORKBENCH_OS}" in
        Linux) _helm-install-linux "${helm_version}" ;;
        Mac)   _helm-install-mac ;;
        *)     log_error "Unsupported OS for helm install"; return 1 ;;
    esac
}

installed-helm() {
    command -v helm &>/dev/null
}

# kubectl through wb tools. set-kubectl (shell/kubernetes.sh) does the
# verified download; this sources it, since wb tools loads only this file.
_containers_inst_dir="$(builtin cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" >/dev/null 2>&1 && pwd)"
install-kubectl() {
    # shellcheck source=shell/kubernetes.sh
    source "${_containers_inst_dir}/kubernetes.sh" || return 1
    set-kubectl -l
}

installed-kubectl() {
    command -v kubectl &>/dev/null
}

# ── Docker and Podman ─────────────────────────────────────────────────────────
# Both run through `wb tools install`, in bash, with workbench-core's Core API
# (get-elevation-command, _wb_have_tty, _read_prompt, the D79 pinned-key
# helpers) already loaded. Supported: Fedora/RHEL (dnf), Debian/Ubuntu (apt),
# Arch (pacman) and macOS (brew). Anything else is refused with a message.
#
# install-docker on Linux is rootless: Docker CE from Docker's own repository,
# then dockerd-rootless-setuptool.sh, a per-user systemd service and
# linger. There is no system docker.service and no docker group. On macOS it
# installs Docker Desktop. install-podman installs podman, toolbox and
# podman-compose, and offers podman-docker when no docker command exists.
#
# List docker before podman in one `wb tools install` run: they run in the
# order given, so the podman-docker offer sees the docker that just went in.

# Docker signs its deb and rpm repositories with different keys. Fingerprints
# read from the keys served at download.docker.com/linux/{ubuntu,debian}/gpg
# and download.docker.com/linux/{fedora,rhel}/gpg on 2026-11-21 with
# `gpg --show-keys --with-colons` (uids "Docker Release (CE deb)" and "Docker
# Release (CE rpm)"). Not yet checked against Docker's documentation by a
# maintainer. A key rotation makes the install fail until this pin is updated
# (workbench-core D79). Public OpenPGP fingerprints, not secrets.
_DOCKER_DEB_KEY_FPR="9DC858229FC7DD38854AE2D88D81803C0EBFCD88" # gitleaks:allow
_DOCKER_RPM_KEY_FPR="060A61C51B558A7F742B77AAC52FEB6B621E9F35" # gitleaks:allow

# True for the real Docker CLI. The podman-docker shim is also a `docker`
# binary, so it is told apart by what `docker --version` prints.
_containers_real_docker() {
    type -P docker &>/dev/null || return 1
    docker --version 2>/dev/null | grep -q '^Docker version'
}

# True when any `docker` binary exists, real or the podman-docker shim.
_containers_any_docker() {
    type -P docker &>/dev/null
}

_containers_distro_supported() {
    case "${WORKBENCH_DISTRO}" in
        rhel|debian|arch) return 0 ;;
        *) return 1 ;;
    esac
}

# Reads one KEY=value field from os-release (without sourcing it).
# _CONTAINERS_OS_RELEASE overrides the path, for tests.
_containers_os_release_field() {
    local field="$1" file="${_CONTAINERS_OS_RELEASE:-/etc/os-release}" line value
    [[ -r "${file}" ]] || return 1
    line="$(grep -E "^${field}=" "${file}" | head -1)" || return 1
    value="${line#*=}"
    value="${value#\"}"
    value="${value%\"}"
    printf '%s' "${value}"
}

# Yes/no question, default no. No terminal to ask on means no.
_containers_confirm() {
    local answer=""
    _wb_have_tty || return 1
    _read_prompt "$1 [y/N] " answer
    case "${answer}" in
        y|Y|yes|Yes|YES) return 0 ;;
        *) return 1 ;;
    esac
}

_containers_pkg_installed() {
    case "${WORKBENCH_DISTRO}" in
        rhel)   rpm -q "$1" &>/dev/null ;;
        debian) dpkg -s "$1" 2>/dev/null | grep -q '^Status: install ok installed' ;;
        arch)   pacman -Q "$1" &>/dev/null ;;
        *)      return 1 ;;
    esac
}

# Debian needs a fresh index before an install; dnf and pacman do not.
_containers_pkg_refresh() {
    local elevation_cmd
    [[ "${WORKBENCH_DISTRO}" == "debian" ]] || return 0
    elevation_cmd="$(get-elevation-command)" || return 1
    ${elevation_cmd} apt-get update
}

_containers_pkg_install() {
    local elevation_cmd
    elevation_cmd="$(get-elevation-command)" || return 1
    case "${WORKBENCH_DISTRO}" in
        rhel)
            if command -v dnf &>/dev/null; then
                ${elevation_cmd} dnf install -y "$@"
            else
                ${elevation_cmd} yum install -y "$@"
            fi
            ;;
        debian) ${elevation_cmd} apt-get install -y "$@" ;;
        arch)   ${elevation_cmd} pacman -S --needed --noconfirm "$@" ;;
        *)      return 1 ;;
    esac
}

_containers_pkg_remove() {
    local elevation_cmd
    elevation_cmd="$(get-elevation-command)" || return 1
    case "${WORKBENCH_DISTRO}" in
        rhel)
            if command -v dnf &>/dev/null; then
                ${elevation_cmd} dnf remove -y "$@"
            else
                ${elevation_cmd} yum remove -y "$@"
            fi
            ;;
        debian) ${elevation_cmd} apt-get remove -y "$@" ;;
        arch)   ${elevation_cmd} pacman -Rs --noconfirm "$@" ;;
        *)      return 1 ;;
    esac
}

# Installs packages that make the tool nicer but are not what was asked for.
# A distro that lacks one of them gets a warning, not a failed install.
# Usage: _containers_pkg_install_optional <what it is> <pkg>...
_containers_pkg_install_optional() {
    local what="$1"
    shift
    _containers_pkg_install "$@" \
        || log_warn "${what}: could not install $* — continuing without it"
}

# ── Podman ────────────────────────────────────────────────────────────────────
# podman-docker puts a `docker` command in front of podman. Only offered when
# no docker binary exists, and only with a terminal to ask on.
_podman-offer-docker-shim() {
    if _containers_any_docker; then
        return 0
    fi
    if _containers_pkg_installed podman-docker; then
        return 0
    fi
    if ! _containers_confirm "podman: no docker command found. Install podman-docker (a 'docker' command that runs podman)?"; then
        log_info "podman: podman-docker not installed. To add it later, install the package 'podman-docker' with your package manager."
        return 0
    fi
    _containers_pkg_install podman-docker \
        || log_warn "podman: could not install podman-docker — continuing without it"
}

# ── podman.socket offer (workbench-core D139) ─────────────────────────────────
# Docker-API clients (lazydocker, docker-compose, testcontainers) reach podman
# through the user's podman.socket. shell/containers.sh points DOCKER_HOST at
# it once it exists; this offers to turn it on.

# _containers_inst_docker_daemon_socket — true when a Docker daemon socket
# exists. A private copy of shell/containers.sh's _containers_docker_daemon_socket
# (that file is not loaded in the `wb tools` process, the same duplication as
# _containers_real_docker). A link to podman's own socket is not Docker: the
# podman-docker package links /run/docker.sock to the rootful podman socket
# and $XDG_RUNTIME_DIR/docker.sock to the rootless one (podman's
# podman-docker.conf, installed as both a system and a user tmpfiles.d entry).
# _CONTAINERS_DOCKER_SOCKETS overrides the system paths, for tests; it is
# split on spaces, so test paths must not contain any. The loop peels one
# word at a time because zsh does not word-split an unquoted expansion.
_containers_inst_docker_daemon_socket() {
    local rest="${_CONTAINERS_DOCKER_SOCKETS:-/var/run/docker.sock /run/docker.sock}" sock
    if [[ -n "${XDG_RUNTIME_DIR:-}" ]]; then
        rest="${rest} ${XDG_RUNTIME_DIR}/docker.sock"
    fi
    while [[ -n "${rest}" ]]; do
        sock="${rest%% *}"
        if [[ "${rest}" == *" "* ]]; then rest="${rest#* }"; else rest=""; fi
        [[ -n "${sock}" && -S "${sock}" ]] || continue
        case "$(readlink "${sock}" 2>/dev/null)" in
            */podman/podman.sock) continue ;;
        esac
        return 0
    done
    return 1
}

# Offers to enable the user's podman.socket. Quiet unless it can help: Linux,
# podman present, not root, and no Docker daemon socket.
_containers_podman_socket_offer() {
    local enable_cmd="systemctl --user enable --now podman.socket"
    [[ "${WORKBENCH_OS}" == "Linux" ]] || return 0
    command -v podman &>/dev/null || return 0
    [[ "$(id -u)" != "0" ]] || return 0
    _containers_inst_docker_daemon_socket && return 0

    if ! systemctl --user show-environment &>/dev/null; then
        log_info "podman: no systemd user session here. Once you have one, enable the Docker-compatible socket with: ${enable_cmd}"
        return 0
    fi
    [[ "$(systemctl --user is-active podman.socket 2>/dev/null)" == "active" ]] && return 0

    if _containers_confirm "podman: enable podman.socket for your user? Docker-API tools such as lazydocker and docker-compose reach podman through it."; then
        if systemctl --user enable --now podman.socket; then
            log_info "Open a new shell: workbench points DOCKER_HOST at it."
        else
            log_warn "podman: could not enable podman.socket. Try: ${enable_cmd}"
        fi
    else
        log_info "podman: to enable the Docker-compatible socket later, run: ${enable_cmd}"
    fi
    return 0
}

_podman-install-linux() {
    local toolbox_pkg
    if ! _containers_distro_supported; then
        log_error "podman: unsupported distro '${WORKBENCH_DISTRO}' (supported: Fedora/RHEL, Debian/Ubuntu, Arch)"
        return 1
    fi
    case "${WORKBENCH_DISTRO}" in
        debian) toolbox_pkg="podman-toolbox" ;;
        *)      toolbox_pkg="toolbox" ;;
    esac

    log_info "Installing podman..."
    _containers_pkg_refresh || return 1
    _containers_pkg_install podman \
        || { log_error "podman: package install failed"; return 1; }
    _containers_pkg_install_optional "podman toolbox" "${toolbox_pkg}"
    _containers_pkg_install_optional "podman compose provider" podman-compose
    _podman-offer-docker-shim
    command -v podman &>/dev/null \
        || { log_error "podman: not found on PATH after the install"; return 1; }
    log_info "Podman installed"
}

_podman-install-mac() {
    command -v brew &>/dev/null || { _containers_brew_missing; return 1; }
    if command -v podman &>/dev/null; then
        brew upgrade podman
    else
        brew install podman || return 1
    fi
    brew list podman-compose &>/dev/null || brew install podman-compose \
        || log_warn "podman: could not install podman-compose — continuing without it"
    log_info "podman: macOS runs containers in a VM. Create and start it once with: podman machine init && podman machine start"
}

install-podman() {
    case "${WORKBENCH_OS}" in
        Linux) _podman-install-linux || return 1; _containers_podman_socket_offer ;;
        Mac)   _podman-install-mac ;;
        *)     log_error "Unsupported OS for podman install"; return 1 ;;
    esac
}

installed-podman() {
    command -v podman &>/dev/null
}

# ── Docker ────────────────────────────────────────────────────────────────────
# podman-docker and docker-ce both own /usr/bin/docker, so the shim has to go
# before Docker goes in.
_docker-clear-podman-shim() {
    _containers_pkg_installed podman-docker || return 0
    if ! _containers_confirm "docker: podman-docker is installed and conflicts with Docker (both provide /usr/bin/docker). Remove it?"; then
        log_error "docker: not installing while podman-docker is present. Remove it first, or run this again in a terminal and answer y."
        return 1
    fi
    _containers_pkg_remove podman-docker
}

# Docker CE for Fedora/RHEL: its own repo, key pinned (D79), only the Docker
# packages allowed from it.
_docker-repo-rpm() {
    local family
    case "$(_containers_os_release_field ID)" in
        fedora) family="fedora" ;;
        rhel)   family="rhel" ;;
        *)      family="centos" ;;   # Rocky, Alma, CentOS Stream: Docker's docs use the centos repo
    esac
    # shellcheck disable=SC2016  # $releasever and $basearch are for dnf, not the shell
    _wb_dnf_vendor_repo \
        --id docker-ce-stable \
        --name "Docker CE Stable" \
        --baseurl "https://download.docker.com/linux/${family}/"'$releasever/$basearch/stable' \
        --key-url "https://download.docker.com/linux/${family}/gpg" \
        --fingerprint "${_DOCKER_RPM_KEY_FPR}" \
        --include docker-ce \
        --include docker-ce-cli \
        --include docker-ce-rootless-extras \
        --include containerd.io \
        --include docker-buildx-plugin \
        --include docker-compose-plugin
}

# Docker CE for Debian/Ubuntu (and Ubuntu derivatives, which take the Ubuntu
# repo and codename): pinned keyring (D79) and a signed-by source.
_docker-repo-deb() {
    local elevation_cmd family codename id id_like
    elevation_cmd="$(get-elevation-command)" || return 1
    id="$(_containers_os_release_field ID)"
    id_like="$(_containers_os_release_field ID_LIKE)"
    case "${id} ${id_like}" in
        *ubuntu*) family="ubuntu"; codename="$(_containers_os_release_field UBUNTU_CODENAME)" ;;
        *)        family="debian"; codename="" ;;
    esac
    [[ -n "${codename}" ]] || codename="$(_containers_os_release_field VERSION_CODENAME)"
    [[ -n "${codename}" ]] || { log_error "docker: could not read the release codename from os-release"; return 1; }

    _wb_apt_keyring_pinned "https://download.docker.com/linux/${family}/gpg" \
        /etc/apt/keyrings/docker.gpg "${_DOCKER_DEB_KEY_FPR}" || return 1
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/${family} ${codename} stable" \
        | ${elevation_cmd} tee /etc/apt/sources.list.d/docker.list >/dev/null
}

# First unused id range for /etc/subuid or /etc/subgid, as first-last.
_docker-next-subid-range() {
    local file="$1" start
    start="$(awk -F: 'BEGIN { next_free = 100000 } { end = $2 + $3; if (end > next_free) next_free = end } END { print next_free }' \
        "${file}" 2>/dev/null)"
    [[ -n "${start}" ]] || start=100000
    printf '%s-%s' "${start}" "$((start + 65535))"
}

# Rootless Docker maps container users onto a range in /etc/subuid and
# /etc/subgid. Most distros create it with the account; add it when missing.
_docker-ensure-subids() {
    local user="$1" elevation_cmd
    # _CONTAINERS_SUBUID_FILE and _CONTAINERS_SUBGID_FILE override the paths, for tests.
    local subuid_file="${_CONTAINERS_SUBUID_FILE:-/etc/subuid}"
    local subgid_file="${_CONTAINERS_SUBGID_FILE:-/etc/subgid}"
    if grep -q "^${user}:" "${subuid_file}" 2>/dev/null && grep -q "^${user}:" "${subgid_file}" 2>/dev/null; then
        return 0
    fi
    elevation_cmd="$(get-elevation-command)" || return 1
    log_info "docker: adding subordinate uid/gid ranges for ${user}"
    ${elevation_cmd} usermod \
        --add-subuids "$(_docker-next-subid-range "${subuid_file}")" \
        --add-subgids "$(_docker-next-subid-range "${subgid_file}")" \
        "${user}"
}

# The Docker CE packages start a system-wide daemon. Rootless only wants the
# per-user one, so the system units are disabled. Called only after a first
# install, never to an existing Docker.
_docker-disable-system-daemon() {
    local elevation_cmd
    elevation_cmd="$(get-elevation-command)" || return 1
    ${elevation_cmd} systemctl disable --now docker.service docker.socket 2>/dev/null
    ${elevation_cmd} rm -f /var/run/docker.sock
    return 0
}

_docker-rootless-setup() {
    local user elevation_cmd
    user="$(id -un)"
    elevation_cmd="$(get-elevation-command)" || return 1

    if [[ "$(id -u)" == "0" ]]; then
        log_error "docker: rootless Docker is set up for a normal user, not root. Run wb as your own user."
        return 1
    fi
    if ! command -v dockerd-rootless-setuptool.sh &>/dev/null; then
        log_error "docker: dockerd-rootless-setuptool.sh not found after install (docker-ce-rootless-extras on Fedora/Debian, rootlesskit on Arch)"
        return 1
    fi
    if ! systemctl --user show-environment &>/dev/null; then
        log_warn "docker: no systemd user session here (a container, WSL2 without systemd, or an ssh session without one). Docker is installed; finish later, from a login session, with: dockerd-rootless-setuptool.sh install"
        return 0
    fi

    _docker-ensure-subids "${user}" || return 1
    dockerd-rootless-setuptool.sh install \
        || { log_error "docker: dockerd-rootless-setuptool.sh install failed"; return 1; }
    systemctl --user enable --now docker.service \
        || { log_error "docker: could not enable the per-user docker.service"; return 1; }
    # Keeps the user's daemon running after logout and starts it at boot.
    ${elevation_cmd} loginctl enable-linger "${user}" \
        || log_warn "docker: could not enable linger for ${user} — the daemon will stop when you log out"
    if docker context inspect rootless &>/dev/null; then
        docker context use rootless >/dev/null
    fi
    log_info "docker: rootless daemon running as ${user}; docker CLI context 'rootless' selected"
}

_docker-install-linux() {
    local first_install=true
    if ! _containers_distro_supported; then
        log_error "docker: unsupported distro '${WORKBENCH_DISTRO}' (supported: Fedora/RHEL, Debian/Ubuntu, Arch)"
        return 1
    fi
    _containers_real_docker && first_install=false

    log_info "Installing Docker (rootless)..."
    _docker-clear-podman-shim || return 1

    case "${WORKBENCH_DISTRO}" in
        rhel)
            _docker-repo-rpm || return 1
            _containers_pkg_install docker-ce docker-ce-cli containerd.io \
                docker-buildx-plugin docker-compose-plugin docker-ce-rootless-extras \
                shadow-utils || { log_error "docker: package install failed"; return 1; }
            _containers_pkg_install_optional "docker rootless storage" fuse-overlayfs
            ;;
        debian)
            _docker-repo-deb || return 1
            _containers_pkg_refresh || return 1
            _containers_pkg_install docker-ce docker-ce-cli containerd.io \
                docker-buildx-plugin docker-compose-plugin docker-ce-rootless-extras \
                uidmap dbus-user-session || { log_error "docker: package install failed"; return 1; }
            ;;
        arch)
            _containers_pkg_install docker docker-compose docker-buildx \
                || { log_error "docker: package install failed"; return 1; }
            _containers_pkg_install rootlesskit slirp4netns fuse-overlayfs \
                || { log_error "docker: could not install the rootless prerequisites (rootlesskit slirp4netns fuse-overlayfs)"; return 1; }
            ;;
    esac

    if [[ "${first_install}" == "true" ]]; then
        _docker-disable-system-daemon
        _docker-rootless-setup
    else
        log_info "docker: already installed — packages updated, existing daemon setup left alone"
    fi
}

_docker-install-mac() {
    command -v brew &>/dev/null || { _containers_brew_missing; return 1; }
    if brew list --cask docker &>/dev/null; then
        brew upgrade --cask docker
    else
        brew install --cask docker || return 1
    fi
    log_info "docker: open Docker Desktop once to finish setup and start the engine"
}

install-docker() {
    case "${WORKBENCH_OS}" in
        Linux) _docker-install-linux ;;
        Mac)   _docker-install-mac ;;
        *)     log_error "Unsupported OS for docker install"; return 1 ;;
    esac
}

installed-docker() {
    _containers_real_docker
}

# ── k9s and lazydocker (workbench-core D139) ──────────────────────────────────
# macOS: Homebrew. Arch: pacman when the repos have the package. Any other
# Linux: the latest upstream release into ~/.local/bin, checked against the
# SHA-256 GitHub publishes for it. One current version on Fedora, Debian and
# SUSE without a third-party repo. Install and upgrade are the same function.

# _containers_gh_binary_install <owner/repo> <asset-regex> <binary>
# Installs <binary> from the latest GitHub release of <owner/repo> into
# ~/.local/bin. <asset-regex> is matched by _wb_gh_release_asset_url and
# must already pin OS and architecture. The asset is checked against the
# SHA-256 GitHub publishes for it; with none published, nothing is
# installed. Handles .tar.gz and .zip; the binary may sit in a subfolder
# of the archive.
_containers_gh_binary_install() {
    local repo="$1" asset_re="$2" bin="$3"
    local api_response url digest tmp_dir asset found

    command -v curl &>/dev/null || { log_error "${bin}: curl is required"; return 1; }
    if ! api_response="$(curl -fsSL "https://api.github.com/repos/${repo}/releases/latest")"; then
        log_error "${bin}: GitHub API request failed (rate limit or network)"
        return 1
    fi
    url="$(_wb_gh_release_asset_url "${api_response}" "${asset_re}")"
    [[ -n "${url}" ]] || { log_error "${bin}: no release asset matching ${asset_re} in ${repo}"; return 1; }
    digest="$(_wb_gh_asset_digest "${api_response}" "${url}")"
    if [[ -z "${digest}" ]]; then
        log_error "${bin}: no published SHA-256 for $(basename "${url}") — refusing to install"
        return 1
    fi

    asset="$(basename "${url}")"
    # Name a missing unpacker here, before downloading anything, rather than
    # report a generic "could not unpack" afterwards on a minimal host.
    case "${asset}" in
        *.tar.gz|*.tgz) command -v tar &>/dev/null || { log_error "${bin}: tar is required to unpack ${asset}"; return 1; } ;;
        *.zip)          command -v unzip &>/dev/null || { log_error "${bin}: unzip is required to unpack ${asset}"; return 1; } ;;
    esac
    tmp_dir="$(mktemp -d)" || { log_error "${bin}: mktemp failed"; return 1; }
    _wb_fetch_verified "${url}" "${tmp_dir}/${asset}" "${digest}" || { rm -rf "${tmp_dir}"; return 1; }

    case "${asset}" in
        *.tar.gz|*.tgz) tar -xzf "${tmp_dir}/${asset}" -C "${tmp_dir}" ;;
        *.zip)          command -v unzip &>/dev/null && unzip -q "${tmp_dir}/${asset}" -d "${tmp_dir}" ;;
        *)              false ;;
    esac || { log_error "${bin}: could not unpack ${asset}"; rm -rf "${tmp_dir}"; return 1; }

    found="$(find "${tmp_dir}" -type f -name "${bin}" -perm -u+x 2>/dev/null | head -1)"
    [[ -n "${found}" ]] || { log_error "${bin}: ${asset} has no executable named ${bin}"; rm -rf "${tmp_dir}"; return 1; }

    mkdir -p "${HOME}/.local/bin"
    install -m 755 "${found}" "${HOME}/.local/bin/${bin}" || { rm -rf "${tmp_dir}"; return 1; }
    rm -rf "${tmp_dir}"
    log_info "${bin} installed to ~/.local/bin/${bin} from ${repo}"
}

# _containers_cli_asset_regex <tool>
# The release asset for this OS and architecture, as an ERE for
# _wb_gh_release_asset_url, or nothing when the architecture is unsupported.
# The names come from each project's .goreleaser.yml: k9s_Linux_<amd64|arm64>
# and lazydocker_<version>_Linux_<x86_64|arm64>, as .tar.gz. A goreleaser
# template can lowercase the OS (lazygit's does), so both spellings are
# accepted. Names read from the source; not yet checked against a live release
# (workbench-core D139 brief §9 item 1).
_containers_cli_asset_regex() {
    local arch
    case "${WORKBENCH_ARCH}" in
        x86_64|amd64)  arch="amd64" ;;
        aarch64|arm64) arch="arm64" ;;
        *) return 1 ;;
    esac
    case "$1:${arch}" in
        k9s:amd64)        printf '%s' '/k9s_[Ll]inux_amd64\.tar\.gz$' ;;
        k9s:arm64)        printf '%s' '/k9s_[Ll]inux_arm64\.tar\.gz$' ;;
        lazydocker:amd64) printf '%s' '/lazydocker_[0-9.]+_[Ll]inux_x86_64\.tar\.gz$' ;;
        lazydocker:arm64) printf '%s' '/lazydocker_[0-9.]+_[Ll]inux_arm64\.tar\.gz$' ;;
        *) return 1 ;;
    esac
}

# _containers_cli_route <tool>
# "package" on macOS, and on Arch when the repos have <tool>; otherwise
# "binary". Fails on any other OS.
_containers_cli_route() {
    case "${WORKBENCH_OS}" in
        Mac) printf 'package' ;;
        Linux)
            if [[ "${WORKBENCH_DISTRO}" == "arch" ]] && pacman -Si "$1" &>/dev/null; then
                printf 'package'
            else
                printf 'binary'
            fi
            ;;
        *) return 1 ;;
    esac
}

# _containers_cli_is_ours <path> <route>
# True when this installer could have put the binary at <path> (workbench-core
# D110). Ours: ~/.local/bin/<name> (the binary route), and for the package
# route a package manager's directory: /usr/bin, /bin, /usr/sbin, /sbin on
# Linux, <brew prefix>/bin on macOS. Anything else (a mise shim, ~/.cargo/bin,
# a distro package on a host that uses the binary route) is the host's.
_containers_cli_is_ours() {
    local dir="${1%/*}" route="$2" brew_prefix=""
    [[ "${dir}" == "${HOME}/.local/bin" ]] && return 0
    [[ "${route}" == "package" ]] || return 1
    if [[ "${WORKBENCH_OS}" == "Mac" ]]; then
        command -v brew &>/dev/null && brew_prefix="$(brew --prefix 2>/dev/null)"
        [[ -n "${brew_prefix}" && "${dir}" == "${brew_prefix}/bin" ]]
        return $?
    fi
    case "${dir}" in
        /usr/bin|/bin|/usr/sbin|/sbin) return 0 ;;
    esac
    return 1
}

# _containers_cli_package_install <package>
# Installs the package, or upgrades it when it is already there.
_containers_cli_package_install() {
    local pkg="$1"
    if [[ "${WORKBENCH_OS}" == "Mac" ]]; then
        command -v brew &>/dev/null || { _containers_brew_missing; return 1; }
        if ! brew list --versions "${pkg}" &>/dev/null; then
            brew install "${pkg}"
        elif [[ -n "$(brew outdated --quiet "${pkg}" 2>/dev/null)" ]]; then
            # Only when brew reports it outdated: `brew upgrade` on a current
            # formula can exit non-zero on some Homebrew versions.
            brew upgrade "${pkg}"
        fi
        return $?
    fi
    # pacman -S --needed installs a newer version of an installed package
    # and skips one that is current.
    _containers_pkg_install "${pkg}"
}

# _containers_install_cli <tool> <owner/repo>
# The shared body of install-k9s and install-lazydocker.
_containers_install_cli() {
    local tool="$1" repo="$2" route found regex
    log_info "Installing or updating ${tool}..."

    route="$(_containers_cli_route "${tool}")" || { log_error "Unsupported OS for ${tool} install"; return 1; }
    found="$(type -P "${tool}" 2>/dev/null)"
    if [[ -n "${found}" ]]; then
        if ! _containers_cli_is_ours "${found}" "${route}"; then
            log_info "${tool} is already installed (${found}) — leaving it; workbench installs only its own copy"
            return 0
        fi
        # A copy in ~/.local/bin comes first on PATH, so refresh that one.
        [[ "${found%/*}" == "${HOME}/.local/bin" ]] && route="binary"
    fi

    if [[ "${route}" == "package" ]]; then
        _containers_cli_package_install "${tool}" \
            || { log_error "${tool}: package install failed"; return 1; }
    else
        regex="$(_containers_cli_asset_regex "${tool}")" \
            || { log_error "${tool}: unsupported architecture ${WORKBENCH_ARCH}"; return 1; }
        _containers_gh_binary_install "${repo}" "${regex}" "${tool}" || return 1
    fi

    if ! type -P "${tool}" &>/dev/null; then
        log_warn "${tool} not on PATH after install — check ~/.local/bin is in PATH"
        return 1
    fi
    log_info "${tool} installed: $(type -P "${tool}")"
}

install-k9s() {
    _containers_install_cli k9s derailed/k9s
}

installed-k9s() {
    command -v k9s &>/dev/null
}

# lazydocker talks to the Docker API; on Linux it ends with the podman.socket
# offer, which is quiet unless the host has podman and no Docker daemon.
install-lazydocker() {
    _containers_install_cli lazydocker jesseduffield/lazydocker || return 1
    if [[ "${WORKBENCH_OS}" == "Linux" ]]; then
        _containers_podman_socket_offer
    fi
    return 0
}

installed-lazydocker() {
    command -v lazydocker &>/dev/null
}
