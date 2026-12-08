# Kubernetes

This page covers kubectl, helm and k9s: how to install a particular kubectl version and switch between versions, the `k` alias, tab completion, and the installers for helm and k9s. Read it when kubectl and your cluster disagree about versions, or when you set up a new machine.

## The problem

kubectl is meant to be within one minor version of the cluster it talks to. You may work with a cluster on 1.29 and another on 1.34. A distro package gives you one version, whichever the distro chose, and replaces it when you update.

`set-kubectl` keeps each version you ask for in its own folder and switches `kubectl` between them. It needs no root.

## kubectl

### `set-kubectl`

```text
set-kubectl [-v <version>] [-l]
set-kubectl <version>
```

Downloads a kubectl release if you do not have it already, and makes `kubectl` run it.

| Option | Effect |
|---|---|
| `-v <version>` | The release to use. `1.31.2` is exact. `1.31` means `1.31.0`. |
| `-l` | The latest stable release, taken from `dl.k8s.io`. `-s` does the same. |
| `-h` | Prints the usage and stops. |

With neither option, the first argument is the version, so `set-kubectl 1.31.2` works. A version that is not two or three numbers separated by dots, such as `v1.31.2` or `latest`, is refused. If `-l` and `-v` are both given, `-l` wins.

```sh
set-kubectl -v 1.29.8      # for the older cluster
set-kubectl 1.34           # 1.34.0
set-kubectl -l             # the newest
kube-version               # check
```

If that version is already the one running, it says so and stops.

### What it does

1. Looks for `~/.local/bin/k8s/kubectl-<version>/kubectl`. When there is none, it downloads kubectl for your system and architecture from `dl.k8s.io` and writes it there. x86-64 and ARM, on Linux and macOS, are supported.
2. Checks the download against the SHA-256 that `dl.k8s.io` publishes for that file. Nothing is written to the folder unless the two match. This proves the file arrived intact. The checksum and the file come from the same host, so it does not prove the release is trustworthy.
3. Runs `kubectl version --client` once. A download that is an error page instead of a program is deleted, and you are asked to run the command again.
4. Points `~/.local/bin/kubectl` at that version, with a link. `~/.local/bin` is on your `PATH` through workbench.

Earlier versions stay where they are, so switching back is instant and downloads nothing. Delete a folder under `~/.local/bin/k8s/` to remove a version.

If `~/.local/bin/kubectl` is a real file and not a link, it is renamed to `kubectl.old`, not deleted.

A kubectl installed elsewhere, with Homebrew or a distro package, is never touched. If it comes earlier on your `PATH`, `set-kubectl` still succeeds but warns that the other one is the one that runs. Remove it or reorder `PATH`.

### `wb tools install kubectl`

```sh
wb tools install kubectl
wb tools upgrade kubectl
```

Runs `set-kubectl -l`: the latest stable release, with the same download, check and link. No root. It does not use Homebrew, even on macOS.

### `k` and `kube-version`

| Alias | Runs | Notes |
|---|---|---|
| `k` | `kubectl` | Defined even when kubectl is not installed. `wb functions` lists it as waiting for kubectl. |
| `kube-version` | The client version | Tries `kubectl version --client --short` first. A kubectl that knows the option prints its own `Client Version:` line. One that does not prints just the number, such as `1.31.2`. |

Neither contacts a cluster.

## Completion

Tab completion for `kubectl` loads in bash and zsh, and in bash `k` completes the same way.

When a shell starts, it runs `kubectl version --client` to read the version, which never contacts a cluster. It keeps kubectl's own completion script in a cache file named for the shell and the version:

```text
~/.cache/workbench/completions/kubectl.bash.v1.31.2.sh
```

A new version makes a new file, and files for other versions of the same shell are deleted. The cache folder follows `XDG_CACHE_HOME` if you set it. Deleting the folder is safe. It is rebuilt at the next shell.

In zsh, a `compinit` run later in your own `.zshrc` would normally drop kubectl's completion. Workbench registers it again before the first prompt.

When kubectl is not installed, nothing is loaded.

## helm

```sh
wb tools install helm
```

The Kubernetes package manager.

- **Linux.** The latest release tarball from `get.helm.sh`, for x86-64 or ARM. It is **checked** against the `.sha256sum` file Helm publishes beside it, which proves the file arrived intact. It needs `curl` and `tar`. It goes to `~/.local/bin/k8s/helm-<version>/helm`, and `~/.local/bin/helm` links to it. No root.
- **Already current.** When the installed version is the latest, it says so and stops.
- **An older copy.** Earlier versions of this module put helm in `/usr/local/bin`. If that file is still there, the installer warns, and prints the `sudo rm` command to remove it. It does not remove it.
- **macOS.** Homebrew (`brew install helm`, or `brew upgrade helm`). Without Homebrew, it stops, and names `wb tools install brew` when workbench-distro is installed.

Older versions stay in their folders. Delete a folder you no longer want.

## k9s

```sh
wb tools install k9s
```

A terminal user interface for browsing and managing a cluster. It installs as lazydocker does, which is described in [Reference](reference.md#k9s-and-lazydocker): Homebrew on macOS, pacman on Arch when it has the package, otherwise the latest release into `~/.local/bin`, **checked** against the SHA-256 GitHub publishes. With no digest, nothing is installed. A `k9s` that workbench did not put there is left alone, with a message.

## Files and undoing it

| What | Where | Removed by |
|---|---|---|
| kubectl versions | `~/.local/bin/k8s/kubectl-<version>/` | Deleting the folder |
| The active kubectl | A link at `~/.local/bin/kubectl` | `rm ~/.local/bin/kubectl` |
| A kubectl that was a real file | `~/.local/bin/kubectl.old` | Deleting it, or moving it back |
| helm versions and link | `~/.local/bin/k8s/helm-<version>/`, `~/.local/bin/helm` | Deleting them |
| Completion cache | `~/.cache/workbench/completions/kubectl.<shell>.<version>.sh` | Deleting it. It is rebuilt. |

`wb remove containers` leaves all of these in place.

## Related

- [Docker and Podman](engines.md): the container engines.
- [Reference](reference.md): every alias, installer and setting in this module.
