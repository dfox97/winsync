# winsync

Two-way sync of a Git repo between a WSL folder and a Windows folder. Work at
native Linux speed in WSL and run the same files from Windows, without pushing
and pulling a branch.

## Requirements

- WSL with Python 3 and Git. No pip packages, admin rights or network access.

## Install

```bash
mkdir -p ~/.local/bin
install -m 755 winsync ~/.local/bin/winsync
```

If `winsync` isn't found, add `~/.local/bin` to your `PATH`.

Set your folders in `~/.bashrc` if they differ from these defaults:

```bash
export WINSYNC_WSL="$HOME/repos"
export WINSYNC_WIN="/mnt/e/repos"
```

## Use

Clone the repo under the same folder name on both sides, on the same branch. Then:

```bash
winsync my-repo --dry-run   # preview, writes nothing
winsync my-repo             # sync and keep watching; Ctrl+C stops
winsync my-repo --once      # sync once
```

If files already differ on the first sync, it stops and asks which side to
trust: `--prefer wsl` or `--prefer windows`.

## Behaviour

- Syncs tracked and untracked files. Never syncs `.git` or gitignored files.
- Run commit, pull and switch in WSL only.
- CRLF/LF-only differences are ignored. Windows text edits arrive in WSL as LF,
  except `.bat`, `.cmd`, `.ps1` and files that already use CRLF in WSL.
- If both sides changed, the newest wins. The WSL and Windows clocks can differ
  slightly, so near-simultaneous edits may pick the wrong one.
- Replaced and deleted files are kept for about 14 days in
  `~/.local/state/winsync/<repo>/backups`.
- Stops if one pass would delete more than 50 files.
- Skips symlinks, names that differ only by case, and Git LFS files where one
  side only has the stub.

## Test

```bash
TEST_WIN_DIR=/mnt/c/some/existing/folder ./test_winsync.sh
```
