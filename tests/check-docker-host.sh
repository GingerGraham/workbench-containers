#!/usr/bin/env bash
# tests/check-docker-host.sh — workbench-containers, workbench-core D139.
#
# shell/containers.sh points DOCKER_HOST at the user's podman socket on a
# host that has podman and no Docker daemon, so Docker-API clients (lazydocker,
# docker-compose, testcontainers) find podman. Real unix sockets in a
# temporary folder, a fake podman, and XDG_RUNTIME_DIR and
# _CONTAINERS_DOCKER_SOCKETS pointed at the temporary folder. bash and zsh
# both run (every register.shell file is sourced into zsh too); SKIP: for zsh
# when it is not installed, and for the whole suite when python3 is absent
# (it makes the sockets).
#
#   - podman socket, no Docker socket: DOCKER_HOST is set;
#   - DOCKER_HOST already set: kept; DOCKER_CONTEXT set: DOCKER_HOST stays unset;
#   - a real Docker socket, or a rootless one in $XDG_RUNTIME_DIR: not set;
#   - podman-docker's links to podman's own socket (system and user) are
#     not Docker: set; a dangling link is nothing at all: set;
#   - the socket list is split in zsh as well as bash;
#   - no podman socket, no podman, off, macOS, no XDG_RUNTIME_DIR: not set.
# Plain bash, numbered OK:/FAIL: checks, no framework.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

FAILED=0
check_no=0
ok()   { check_no=$((check_no + 1)); echo "OK:   [$check_no] $*"; }
fail() { check_no=$((check_no + 1)); echo "FAIL: [$check_no] $*"; FAILED=$((FAILED + 1)); }

if ! command -v python3 &>/dev/null; then
    echo "SKIP: python3 not installed (it creates the unix sockets)"
    exit 0
fi

# A short path: a unix socket path is limited to about 100 characters.
WORK="$(mktemp -d /tmp/wbdh.XXXXXX)" || { echo "FAIL: mktemp -d failed"; exit 1; }
trap 'rm -rf "${WORK}"' EXIT

HOSTBIN="${WORK}/hostbin"
mkdir -p "${HOSTBIN}"
_p="$(command -v readlink)" || { echo "FAIL: host tool readlink not found"; exit 1; }
ln -s "${_p}" "${HOSTBIN}/readlink"
PODMAN_BIN="${WORK}/podman-bin"
mkdir -p "${PODMAN_BIN}"
printf '#!/bin/sh\nexit 0\n' > "${PODMAN_BIN}/podman"
chmod +x "${PODMAN_BIN}/podman"

# mksock <path> — a listening-less unix socket file at <path>.
mksock() {
    mkdir -p "$(dirname "$1")"
    python3 -I -c 'import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1])' "$1"
}

cat > "${WORK}/scenario.sh" <<'EOF'
log_debug() { :; }
log_info()  { :; }
log_warn()  { :; }
log_error() { :; }
_wb_declare_availability() { :; }
_wb_alias_availability()   { :; }
workbench_alias_define()   { :; }
# shellcheck disable=SC1091
. "${REPO_ROOT}/shell/containers.sh"
printf 'DOCKER_HOST=%s\n' "${DOCKER_HOST-<unset>}"
EOF

CASE_NO=0
# run_case <shell> <path-dirs> [VAR=value ...] — a clean environment, a
# fresh runtime folder (made by the caller as ${CASE_DIR}), containers.sh
# sourced; prints what DOCKER_HOST ended up as.
run_case() {
    local shell_bin path_dirs="$2"
    shell_bin="$(command -v "$1")"
    shift 2
    env -i HOME="${WORK}" PATH="${path_dirs}" REPO_ROOT="${REPO_ROOT}" WORKBENCH_OS=Linux \
        "$@" "${shell_bin}" "${WORK}/scenario.sh" 2>&1 | sed -n 's/^DOCKER_HOST=//p'
}

# new_case — a fresh folder with the podman socket in it; sets CASE_DIR.
new_case() {
    CASE_NO=$((CASE_NO + 1))
    CASE_DIR="${WORK}/c${CASE_NO}"
    mksock "${CASE_DIR}/xdg/podman/podman.sock"
}

expect() { # <label> <got> <want>
    if [[ "$2" == "$3" ]]; then ok "$1"; else fail "$1 (got '$2', want '$3')"; fi
}

for sh in bash zsh; do
    if ! command -v "${sh}" &>/dev/null; then
        echo "SKIP: ${sh} not installed"
        continue
    fi
    P="${PODMAN_BIN}:${HOSTBIN}"
    NO_SOCKETS="${WORK}/none/docker.sock"

    new_case
    expect "${sh}: podman socket, no Docker socket: DOCKER_HOST points at it" \
        "$(run_case "${sh}" "${P}" XDG_RUNTIME_DIR="${CASE_DIR}/xdg" _CONTAINERS_DOCKER_SOCKETS="${NO_SOCKETS}")" \
        "unix://${CASE_DIR}/xdg/podman/podman.sock"

    expect "${sh}: DOCKER_HOST already set: kept" \
        "$(run_case "${sh}" "${P}" XDG_RUNTIME_DIR="${CASE_DIR}/xdg" _CONTAINERS_DOCKER_SOCKETS="${NO_SOCKETS}" DOCKER_HOST=tcp://example:2375)" \
        "tcp://example:2375"
    expect "${sh}: DOCKER_CONTEXT set: DOCKER_HOST stays unset" \
        "$(run_case "${sh}" "${P}" XDG_RUNTIME_DIR="${CASE_DIR}/xdg" _CONTAINERS_DOCKER_SOCKETS="${NO_SOCKETS}" DOCKER_CONTEXT=rootless)" \
        "<unset>"

    new_case
    mksock "${CASE_DIR}/run/docker.sock"
    expect "${sh}: a real Docker socket in the list: not set" \
        "$(run_case "${sh}" "${P}" XDG_RUNTIME_DIR="${CASE_DIR}/xdg" _CONTAINERS_DOCKER_SOCKETS="${CASE_DIR}/run/docker.sock")" \
        "<unset>"
    expect "${sh}: the Docker socket is the second of two listed paths: not set" \
        "$(run_case "${sh}" "${P}" XDG_RUNTIME_DIR="${CASE_DIR}/xdg" _CONTAINERS_DOCKER_SOCKETS="${CASE_DIR}/missing.sock ${CASE_DIR}/run/docker.sock")" \
        "<unset>"

    new_case
    mksock "${CASE_DIR}/run-podman/podman/podman.sock"
    mkdir -p "${CASE_DIR}/run"
    ln -s "${CASE_DIR}/run-podman/podman/podman.sock" "${CASE_DIR}/run/docker.sock"
    expect "${sh}: podman-docker's link to rootful podman is not Docker: set" \
        "$(run_case "${sh}" "${P}" XDG_RUNTIME_DIR="${CASE_DIR}/xdg" _CONTAINERS_DOCKER_SOCKETS="${CASE_DIR}/run/docker.sock")" \
        "unix://${CASE_DIR}/xdg/podman/podman.sock"

    new_case
    ln -s "${CASE_DIR}/xdg/podman/podman.sock" "${CASE_DIR}/xdg/docker.sock"
    expect "${sh}: podman-docker's user link to rootless podman is not Docker: set" \
        "$(run_case "${sh}" "${P}" XDG_RUNTIME_DIR="${CASE_DIR}/xdg" _CONTAINERS_DOCKER_SOCKETS="${NO_SOCKETS}")" \
        "unix://${CASE_DIR}/xdg/podman/podman.sock"

    new_case
    mkdir -p "${CASE_DIR}/run"
    ln -s "${CASE_DIR}/gone/podman/podman.sock" "${CASE_DIR}/run/docker.sock"
    expect "${sh}: a dangling link is no socket: set" \
        "$(run_case "${sh}" "${P}" XDG_RUNTIME_DIR="${CASE_DIR}/xdg" _CONTAINERS_DOCKER_SOCKETS="${CASE_DIR}/run/docker.sock")" \
        "unix://${CASE_DIR}/xdg/podman/podman.sock"

    new_case
    mksock "${CASE_DIR}/xdg/docker.sock"
    expect "${sh}: rootless Docker's \$XDG_RUNTIME_DIR/docker.sock: not set" \
        "$(run_case "${sh}" "${P}" XDG_RUNTIME_DIR="${CASE_DIR}/xdg" _CONTAINERS_DOCKER_SOCKETS="${NO_SOCKETS}")" \
        "<unset>"

    new_case
    rm -f "${CASE_DIR}/xdg/podman/podman.sock"
    expect "${sh}: no podman socket: not set" \
        "$(run_case "${sh}" "${P}" XDG_RUNTIME_DIR="${CASE_DIR}/xdg" _CONTAINERS_DOCKER_SOCKETS="${NO_SOCKETS}")" \
        "<unset>"

    new_case
    expect "${sh}: no podman on PATH: not set" \
        "$(run_case "${sh}" "${HOSTBIN}" XDG_RUNTIME_DIR="${CASE_DIR}/xdg" _CONTAINERS_DOCKER_SOCKETS="${NO_SOCKETS}")" \
        "<unset>"
    expect "${sh}: WORKBENCH_CONTAINERS_DOCKER_HOST=off: not set" \
        "$(run_case "${sh}" "${P}" XDG_RUNTIME_DIR="${CASE_DIR}/xdg" _CONTAINERS_DOCKER_SOCKETS="${NO_SOCKETS}" WORKBENCH_CONTAINERS_DOCKER_HOST=off)" \
        "<unset>"
    expect "${sh}: WORKBENCH_OS=Mac: not set" \
        "$(run_case "${sh}" "${P}" XDG_RUNTIME_DIR="${CASE_DIR}/xdg" _CONTAINERS_DOCKER_SOCKETS="${NO_SOCKETS}" WORKBENCH_OS=Mac)" \
        "<unset>"
    expect "${sh}: no XDG_RUNTIME_DIR: not set" \
        "$(run_case "${sh}" "${P}" _CONTAINERS_DOCKER_SOCKETS="${NO_SOCKETS}")" \
        "<unset>"
done

echo
echo "==============================="
echo "Total OK/FAIL checks: ${check_no}, failed: ${FAILED}"
echo "==============================="
[[ "${FAILED}" -eq 0 ]]
