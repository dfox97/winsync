#!/bin/bash
# Uses throwaway repos only. Set TEST_WIN_DIR to a folder on a Windows drive, e.g. /mnt/c/Users/you/AppData/Local/Temp
here=$(cd "$(dirname "$0")" && pwd)
L=$(mktemp -d); W=$(mktemp -d "${TEST_WIN_DIR:-$here}/wintest.XXXX")
trap 'kill $pid 2>/dev/null; rm -rf "$L" "$W"' EXIT
export WINSYNC_WSL=$L WINSYNC_WIN=$W WINSYNC_STATE=$L/.state
ws() { python3 "$here/winsync" r "$@" 2>&1; }
ok() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fi; }
a=$L/r; b=$W/r; mkdir "$a" "$b"; git -C "$a" init -q; git -C "$b" init -q
printf 'one\ntwo\n' >"$a/crlf.txt"; printf 'one\r\ntwo\r\n' >"$b/crlf.txt"
echo same | tee "$a/s.txt" >"$b/s.txt"
echo ignored/ | tee "$a/.gitignore" >"$b/.gitignore"; mkdir "$a/ignored"; echo x >"$a/ignored/f"
printf 'version https://git-lfs.github.com/spec/v1\noid x\n' >"$a/art.bin"; printf 'REAL\0' >"$b/art.bin"
echo L >"$a/diff.txt"; echo W >"$b/diff.txt"
ws --dry-run >/dev/null; ok "dry run writes nothing" '[ ! -e $L/.state ]'
out=$(ws --once); ok "first sync refuses to guess" '[[ $out == *--prefer* && $(cat $b/diff.txt) == W ]]'
ws --once --prefer wsl >/dev/null
ok "prefer wsl" '[ "$(cat $b/diff.txt)" = L ]'
ok "loser backed up" 'grep -rqx W $L/.state/r/backups'
ok "CRLF-only difference left alone" 'grep -q $'"'\r'"' $b/crlf.txt && ! grep -q $'"'\r'"' $a/crlf.txt'
ok "LFS real file kept" 'grep -q REAL $b/art.bin && grep -q git-lfs $a/art.bin'
ok "ignored not synced" '[ ! -e $b/ignored ]'
out=$(ws --once | grep -v LFS); ok "idle sync does nothing" '[ -z "$out" ]'
mkdir "$a/d e"; echo n >"$a/d e/ü.txt"; printf 'w\r\n' >"$b/new.txt"; printf 'one\r\nTWO\r\n' >"$b/crlf.txt"
chmod 755 "$a/s.txt"; echo edited >"$b/s.txt"
ws --once >/dev/null
ok "new file to windows" '[ -e "$b/d e/ü.txt" ]'
ok "windows edits reach wsl as LF" '[ "$(cat $a/crlf.txt)" = "$(printf "one\nTWO")" ] && [ "$(cat $a/new.txt)" = w ]'
ok "exec bit kept" '[ -x $a/s.txt ] && grep -q edited $a/s.txt'
rm "$a/new.txt" "$b/d e/ü.txt"; ws --once >/dev/null
ok "deletes propagate both ways" '[ ! -e $b/new.txt ] && [ ! -e "$a/d e/ü.txt" ]'
echo old >"$a/diff.txt"; sleep 4; echo newer >"$b/diff.txt"; ws --once >/dev/null
ok "conflict: newest wins, other backed up" 'grep -q newer $a/diff.txt && grep -rqx old $L/.state/r/backups'
rm "$a/diff.txt"; echo keep >"$b/diff.txt"; ws --once >/dev/null
ok "edit beats delete" 'grep -q keep $a/diff.txt'
mkdir "$a/m"; for i in $(seq 60); do echo $i >"$a/m/$i"; done; ws --once >/dev/null; rm -r "$a/m"
out=$(ws --once); ok "mass delete stops" '[[ $out == *Stopped* && -e $b/m/60 ]]'
mkdir "$a/m"; for i in $(seq 60); do echo $i >"$a/m/$i"; done; ws --once >/dev/null
mv "$b" "$b.off"; ws --once >/dev/null; ok "missing drive deletes nothing" '[ -e $a/s.txt ]'; mv "$b.off" "$b"
python3 "$here/winsync" r >"$L/log" 2>&1 & pid=$!
sleep 3; echo live >"$a/live1"; echo live >"$b/live2"; sleep 5
ok "watch mode both ways" '[ -e $b/live1 ] && [ -e $a/live2 ]'
out=$(ws --once); ok "second instance refused" '[[ $out == *already* ]]'
ok "no temp files left" '[ -z "$(find $a $b -name ".winsync-*")" ]'
