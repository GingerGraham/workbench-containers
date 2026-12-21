#!/usr/bin/env bash
# tests/check-zz-diagnose-kubectl-ci.sh — TEMPORARY diagnostic, not for merge.
# Replays check-kubectl-completion.sh's failing "user compinit AFTER the file"
# scenario with zsh's full output (the real suite filters it to probe lines),
# and prints the runner's zsh and coreutils details. Always passes.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
COMPLETION="${REPO_ROOT}/shell/completions/kubernetes.sh"
ZSH="$(command -v zsh)" || { echo "DIAG: no zsh"; echo "OK:   [1] diagnostic skipped"; exit 0; }

section() { echo; echo "DIAG ===== $* ====="; }

section "versions"
"${ZSH}" --version
uname -a
grep -E '^(PRETTY_NAME|VERSION_ID)=' /etc/os-release
dpkg -l zsh zsh-common coreutils 2>/dev/null | tail -3
for _t in mv ls cp rm mkdir; do
    _p="$(command -v "${_t}")"
    echo "${_t}: ${_p} -> $(readlink -f "${_p}")"
    "${_p}" --version 2>&1 | head -1
done

section "zsh directory ownership and modes (compaudit)"
ls -ldn /usr/share/zsh /usr/share/zsh/vendor-completions /usr/share/zsh/vendor-functions /usr/share/zsh/functions /usr/share/zsh/functions/Completion /usr/local/share/zsh/site-functions 2>&1
stat -c '%n owner=%U(%u) group=%G(%g) mode=%a' /usr/share/zsh /usr/share/zsh/vendor-completions 2>&1
echo "whoami: $(id)"; umask
ls -ld /usr/share /usr 2>&1
ls -l /usr/share/zsh/vendor-completions 2>&1 | head -5
dpkg -S /usr/share/zsh/vendor-completions 2>&1 | head -2

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT
BIN="${WORK}/bin"
mkdir -p "${BIN}"
for _t in mkdir rm mv ls cp grep head sed cat dirname basename sort uname tr; do
    _p="$(command -v "${_t}")" || continue
    ln -s "${_p}" "${BIN}/${_t}"
done
cat > "${BIN}/kubectl" <<'KEOF'
#!/bin/sh
case "$*" in
    "version --client -o json")
        printf '{\n  "clientVersion": {\n    "gitVersion": "v1.99.0"\n  }\n}\n' ;;
    "completion zsh")
        printf '#compdef kubectl\ncompdef _kubectl kubectl\n\n_kubectl() { :; }\n' ;;
    "completion bash")
        printf '__start_kubectl() { :; }\n' ;;
esac
KEOF
chmod +x "${BIN}/kubectl"

section "BIN symlinks"
ls -l "${BIN}"
echo "TMPDIR/WORK owner+mode: $(stat -c '%U:%G %a' "${WORK}")"

# probe <name> <.zshrc body> <extra zsh flags...> — full, unfiltered output.
probe() {
    local name="$1" rc="$2" home="${WORK}/home-$1"
    shift 2
    mkdir -p "${home}"
    printf 'PROMPT=\n%s\n' "${rc}" > "${home}/.zshrc"
    section "scenario ${name}: $*"
    printf '%s\n' \
        'print "KUBECTL:${_comps[kubectl]:-unset}"' \
        'print "COMPDEF:${+functions[compdef]}"' \
        'print "HOOK:${precmd_functions[(r)_containers_kubectl_completion_rearm]:-gone}"' \
        'print "COMPDEF_TYPE:$(whence -w compdef 2>&1)"' \
        'print "FPATH:${fpath[*]}"' \
        'print "ZCOMPDUMP:$(ls -la ${HOME}/.zcompdump* 2>&1 | tr "\n" ";")"' \
        'exit' \
        | env -i HOME="${home}" ZDOTDIR="${home}" PATH="${BIN}" TERM=dumb \
            WORKBENCH_SHELL=zsh WORKBENCH_OS=Linux \
            "${ZSH}" -d -i "$@" 2>&1
    echo "DIAG exit status: ${PIPESTATUS[1]}"
    echo "DIAG home contents:"; ls -la "${home}" 2>&1
}

AFTER_RC="source ${COMPLETION}
autoload -Uz compinit
compinit"

probe after "${AFTER_RC}"
probe after-compaudit "${AFTER_RC}
print \"COMPAUDIT:\$(compaudit 2>&1 | tr '\n' ' ')\""
probe after-trace "${AFTER_RC}" -x
probe before "autoload -Uz compinit
compinit
source ${COMPLETION}"
probe bare "source ${COMPLETION}"

echo
echo "OK:   [1] diagnostic printed"
exit 0
