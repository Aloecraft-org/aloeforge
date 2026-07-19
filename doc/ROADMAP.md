# aloeforge — Roadmap & Open Items

Status: first working build (2026-07-19). Gitea + aloelite in one
container; two-file persistence proven through install, HTTP + SSH
clone/push, and restart survival.

## Naming

"aloeforge" is a working folder name, not a decision. Naming pass
pending (owner; no invented Aloe- prefixes without deliberate choice).

## Validation gaps (before calling it done)

- [ ] **SIGKILL test** — push a commit, `docker kill`, restart, verify
  the fresh commit + login + host keys survive. The ctrl-c restart
  proved the graceful trap, not crash durability. This is the headline
  claim; do not publish the image without it.
- [ ] **Graceful-stop checkpoint proof** — after `docker stop`, no (or
  tiny) `forge.sqlite-wal` in forge-data.
- [ ] **Portability finale** — stop, `cp -r forge-data` elsewhere, run a
  second container against the copy on other ports.
- [ ] **Encrypted first boot** — FORGE_PIN path end to end, including
  wrong-PIN fail-fast on second boot.
- [ ] **Second kill+restart over SSH** — no host-key warning (keys on
  the volume).

## Build & ship

- [ ] `backup` / `restore` as in-image scripts (checkpoint+copy the
  volume; `VACUUM INTO` the sidecar; back to back). README currently
  documents the manual form.
- [ ] Bump aloelite pin when 0.3.0 final ships (currently ==0.3.0rc4).
- [ ] Decide gitea base-tag update policy (pinned :1.24; bumps are
  deliberate, mount-at-/data assumption re-verified each bump).
- [ ] Publish image (registry + README quickstart pull line).
- [ ] Makefile targets: build/run/kill-test/backup.

## Design questions parked

- **DB-in-volume**: gitea.db could move onto the aloelite volume with
  `SQLITE_JOURNAL_MODE=TRUNCATE` (certified mode), collapsing to ONE
  file — at the cost of nested-live-SQLite backup semantics. Sidecar
  chosen deliberately for the clean snapshot story; revisit if the
  two-file story ever grates.
- **Queue durability**: `TYPE=channel` drops in-flight webhooks on
  restart. Acceptable for homelab; a redis sidecar or level-on-a-real-dir
  are the escapes if not.
- **Postgres future**: if aloelite grows a server-mode (pg) backend,
  aloelite + gitea on one Postgres = single-transaction whole-forge
  backup. Tracked on the aloelite side.

## Upstream (aloelite) items this project surfaced

Tracked here so they feed back; fixes land in aloelite, not this repo:

- [x] Flush-time commit for streaming handles (shipped rc3; ref-loss on
  daemon death).
- [x] Dup'd-fd write-after-flush → convert to rw handle (shipped rc4;
  sh redirects broke).
- [ ] `_wrap` should log translated exceptions at debug level (silent
  EIO cost a probe cycle).
- [ ] Regression test: write → flush → write again → release, full
  content asserted.
- [ ] Unattended daemon-death investigation still open (dmesg/journalctl
  on next occurrence).
- [ ] uid/gid metadata (Option B) if the run-as-git arrangement ever
  proves insufficient.
