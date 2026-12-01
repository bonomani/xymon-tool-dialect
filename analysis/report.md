# cross-check: real tool output vs parser expectations
xymon ? · 2026-12-01
df=whole-token · ps=substring · ports=positional (each mirrors its parser)

| os | section | build | result | detail |
|---|---|---|---|---|
| aix | disk | aix-7.3 | PASS | free/cap/mount present |
| aix | procs | aix-7.3 | PASS | cmd col 'COMMAND' found |
| darwin | disk | darwin-23.0.0 | PASS | free/cap/mount present |
| freebsd | disk | freebsd-14.1 | PASS | free/cap/mount present |
| hp-ux | disk | hp-ux-B.11.31 | PASS | free/cap/mount present |
| linux | disk | busybox-1.36 | **FAIL** | missing: cap(Capacity) · header: `Filesystem           1K-blocks      Used Available Use% Mounted on` |
| linux | disk | edge-capacitypct | **FAIL** | missing: cap(Capacity) · header: `Filesystem 1024-blocks Used Available Capacity% Mounted on` |
| linux | disk | gnu-coreutils-8.32 | PASS | free/cap/mount present |
| linux | ports | busybox-1.30.1 | PASS | state at col 5, addrs at 3/4 |
| linux | ports | edge-shift | **FAIL** | no connection row with a TCP state at col 5 (cols shifted?) |
| linux | ports | gnu-nettools | PASS | state at col 5, addrs at 3/4 |
| linux | procs | busybox-1.36 | **FAIL** | no 'CMD'/- in header: `PID   USER     TIME  COMMAND` |
| linux | procs | procps-3.3.17 | PASS | cmd col 'CMD' found |
| sunos | disk | sunos-5.11 | PASS | free/cap/mount present |
| sunos | ports | sunos-5.11 | PASS | state at col 6, addrs at 0/1 |
