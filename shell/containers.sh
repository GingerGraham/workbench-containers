#!/usr/bin/env bash
# shell/containers.sh — workbench-containers
# Container tool configuration — Docker and Podman aliases. Registered at
# tier: tools (workbench.yml), sourced unconditionally; each block guards
# on the tool it needs.
# Ported from workbench-precursor's tools/containers.sh. The installers for
# both tools (wb tools install docker|podman) are in shell/installers.sh.

# ── aliases ───────────────────────────────────────────────────────────────────
# A real docker binary on PATH, ignoring aliases (this file's own
# docker→podman one, or the user's). `command -v` won't do: zsh reports an
# alias ahead of a binary. Tested in planning in bash and zsh, with and
# without the alias.
_containers_docker_bin() {
    if [[ -n "${ZSH_VERSION:-}" ]]; then
        whence -p docker &>/dev/null
    else
        type -P docker &>/dev/null
    fi
}

# The docker-prefixed aliases below are only ever defined once the
# docker-binary guard has passed, but the getter's static-grep listing
# (core-generated, workbench-core D89) can't see that runtime guard, so
# without this it would list them even on hosts without docker. Declare
# their availability predicates so the listing matches reality.
_wb_alias_availability --needs "docker (the binary, not the podman alias)" --install docker \
    _containers_docker_bin d dps dpsa di drm drmi dex dlog

if _containers_docker_bin; then
    workbench_alias_define d containers "docker"
    workbench_alias_define dps containers "docker ps"
    workbench_alias_define dpsa containers "docker ps -a"
    workbench_alias_define di containers "docker images"
    workbench_alias_define drm containers "docker rm"
    workbench_alias_define drmi containers "docker rmi"
    workbench_alias_define dex containers "docker exec -it"
    workbench_alias_define dlog containers "docker logs"
fi

if command -v podman &>/dev/null; then
    workbench_alias_define pd containers "podman"
    workbench_alias_define pdps containers "podman ps"
    workbench_alias_define pdpsa containers "podman ps -a"
    workbench_alias_define pdi containers "podman images"
fi

# Same reasoning as the docker block above, for the podman-prefixed
# aliases.
_wb_declare_availability podman pd pdps pdpsa pdi

# Prefer podman over docker when both are available (rootless-first)
_containers_docker_shim_ok() { command -v podman &>/dev/null && ! _containers_docker_bin; }
_wb_alias_availability --needs "podman, and no docker binary" _containers_docker_shim_ok docker
if _containers_docker_shim_ok; then
    workbench_alias_define docker containers "podman"
fi

# ── Docker API on podman-only hosts (workbench-core D139) ─────────────────────
# Docker-API clients (lazydocker, docker-compose, testcontainers) find no
# daemon on a host with rootless podman and no Docker. podman serves the
# same API on the user's podman.socket, so point DOCKER_HOST at it — only
# when nothing else is configured and no Docker daemon socket exists.
# WORKBENCH_CONTAINERS_DOCKER_HOST=off disables this. Runs no programs
# unless a docker.sock exists (then one readlink).

# _containers_docker_daemon_socket — true when a Docker daemon socket
# exists. A link to podman's own socket doesn't count: the podman-docker
# package links /run/docker.sock to the rootful podman socket, and
# $XDG_RUNTIME_DIR/docker.sock to the rootless one (podman's
# podman-docker.conf is installed as a system and a user tmpfiles.d entry).
# Rootless-first, as for stacks (D129). _CONTAINERS_DOCKER_SOCKETS overrides
# the system paths, for tests; it is split on spaces, so test paths must not
# contain any. The loop peels one word at a time because zsh does not
# word-split an unquoted expansion.
_containers_docker_daemon_socket() {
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

_containers_podman_docker_host_wanted() {
    [[ "${WORKBENCH_OS}" == "Linux" ]] || return 1
    [[ "${WORKBENCH_CONTAINERS_DOCKER_HOST:-auto}" == "auto" ]] || return 1
    [[ -z "${DOCKER_HOST:-}" && -z "${DOCKER_CONTEXT:-}" ]] || return 1
    command -v podman >/dev/null 2>&1 || return 1
    _containers_docker_daemon_socket && return 1
    [[ -n "${XDG_RUNTIME_DIR:-}" && -S "${XDG_RUNTIME_DIR}/podman/podman.sock" ]]
}

if _containers_podman_docker_host_wanted; then
    export DOCKER_HOST="unix://${XDG_RUNTIME_DIR}/podman/podman.sock"
fi

# True when the real docker CLI has the compose plugin. Looks for the plugin
# file instead of running `docker compose version`, which would start the
# docker CLI on every shell start. The directories are where Docker's own
# packages, Docker Desktop, Homebrew and a user install put it.
_containers_docker_compose_plugin() {
    local _dir
    _containers_docker_bin || return 1
    for _dir in \
        "${DOCKER_CONFIG:-${HOME}/.docker}/cli-plugins" \
        /usr/libexec/docker/cli-plugins \
        /usr/lib/docker/cli-plugins \
        /usr/local/libexec/docker/cli-plugins \
        /usr/local/lib/docker/cli-plugins; do
        [[ -x "${_dir}/docker-compose" ]] && return 0
    done
    return 1
}

# DOCKER_COMPOSE_CMD wins; otherwise whichever compose is installed:
# docker-compose, then the docker compose plugin, then podman-compose.
_containers_compose_cmd() {
    if [[ -n "${DOCKER_COMPOSE_CMD:-}" ]]; then printf '%s' "${DOCKER_COMPOSE_CMD}"
    elif command -v docker-compose &>/dev/null; then printf 'docker-compose'
    elif _containers_docker_compose_plugin; then printf 'docker compose'
    elif command -v podman-compose &>/dev/null; then printf 'podman-compose'
    else return 1
    fi
}
_wb_alias_availability --needs "docker-compose, the docker compose plugin or podman-compose (or DOCKER_COMPOSE_CMD)" \
    _containers_compose_cmd dc
if _containers_compose_cmd >/dev/null; then
    workbench_alias_define dc containers "$(_containers_compose_cmd)"
fi
