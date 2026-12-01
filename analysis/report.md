# cross-check: real tool output vs parser expectations
xymon 441ec4ee18893413f0b6bb8099370c5c3b92824a · 2026-12-01
disk/inode=whole-token · procs=substring · ports=positional (each mirrors its parser)

## stage 1 — raw tool output (capture.sh runs the command directly)

| os | section | build | result | detail |
|---|---|---|---|---|
| aix | disk | aix-7.3 | PASS | free/cap/mount present |
| aix | procs | aix-7.3 | PASS | cmd col 'COMMAND' found |
| darwin | disk | darwin-23.0.0 | MISSING | no sample |
| darwin | disk | darwin-25.6.0 | MISSING | no sample |
| darwin | inode | darwin-25.6.0 | MISSING | no sample |
| darwin | procs | darwin-25.6.0 | PASS | cmd col 'COMMAND' found |
| freebsd | disk | freebsd-14.1 | MISSING | no sample |
| freebsd | disk | freebsd-15.1-RELEASE-p6 | PASS | free/cap/mount present |
| freebsd | ports | freebsd-15.1-RELEASE-p6 | PASS | state at col 5, addrs at 3/4 |
| freebsd | procs | freebsd-15.1-RELEASE-p6 | PASS | cmd col 'COMMAND' found |
| hp-ux | disk | hp-ux-B.11.31 | PASS | free/cap/mount present |
| linux | disk | busybox-1.36 | **FAIL** | missing: cap(Capacity) · header: `Filesystem           1K-blocks      Used Available Use% Mounted on` |
| linux | disk | busybox-1.36.1 | PASS | free/cap/mount present |
| linux | disk | edge-capacitypct | **FAIL** | missing: cap(Capacity) · header: `Filesystem 1024-blocks Used Available Capacity% Mounted on` |
| linux | disk | gnu-coreutils-8.32 | PASS | free/cap/mount present |
| linux | disk | gnu-coreutils-9.1 | PASS | free/cap/mount present |
| linux | disk | gnu-coreutils-9.4 | PASS | free/cap/mount present |
| linux | disk | gnu-coreutils-9.5 | PASS | free/cap/mount present |
| linux | inode | busybox-1.36.1 | **FAIL** | missing: free(IFree) cap(IUse%) · header: `Filesystem              Inodes      Used Available Capacity Mounted on` |
| linux | inode | gnu-coreutils-8.32 | PASS | free/cap/mount present |
| linux | inode | gnu-coreutils-9.1 | PASS | free/cap/mount present |
| linux | inode | gnu-coreutils-9.4 | PASS | free/cap/mount present |
| linux | inode | gnu-coreutils-9.5 | PASS | free/cap/mount present |
| linux | ports | busybox-1.30.1 | PASS | state at col 5, addrs at 3/4 |
| linux | ports | busybox-1.36.1 | **FAIL** | no connection row with a TCP state at col 5 (cols shifted?) |
| linux | ports | edge-shift | **FAIL** | no connection row with a TCP state at col 5 (cols shifted?) |
| linux | ports | gnu-nettools | PASS | state at col 5, addrs at 3/4 |
| linux | procs | busybox-1.36 | **FAIL** | no 'CMD'/- in header: `PID   USER     TIME  COMMAND` |
| linux | procs | busybox-1.36.1 | **FAIL** | no 'CMD'/- in header: `` |
| linux | procs | procps-3.3.17 | PASS | cmd col 'CMD' found |
| linux | procs | procps-4.0.4 | PASS | cmd col 'CMD' found |
| netbsd | disk | netbsd-11.1 | PASS | free/cap/mount present |
| netbsd | procs | netbsd-11.1 | PASS | cmd col 'COMMAND' found |
| openbsd | disk | openbsd-8.0 | PASS | free/cap/mount present |
| openbsd | procs | openbsd-8.0 | PASS | cmd col 'COMMAND' found |
| sunos | disk | sunos-5.11 | PASS | free/cap/mount present |
| sunos | ports | sunos-5.11 | PASS | state at col 6, addrs at 0/1 |

## stage 2 — clientlog (the section the real client emits)

| os | section | lane | result | detail |
|---|---|---|---|---|
| linux | disk | debian-12 | PASS | free/cap/mount present |
| linux | inode | debian-12 | PASS | free/cap/mount present |
| linux | ports | debian-12 | PASS | state at col 5, addrs at 3/4 |
