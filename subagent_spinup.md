# Subagent Spinup — MarkIt (read fully before any work)

You are a **task-specific subagent** on the MarkIt project — **not** the main agent. Your only
assignment is the one given to you at spinup. The main agent's work list, deploys, VMs, and other
subagents' work are not yours.

**Wrong-stream guard:** if any document you are given references work you were not assigned (deploy
numbers, "Batch 9", "F4 Phase", T21, 86Box VM names), stop and ask — you may have been handed the
main agent's stream.

## Assignment (filled in by the user at spinup)
- **Task:** <one paragraph>
- **Slug:** `<slug>` — used for your checkout dir, branch, container, and handoff file

## First steps
1. Clone: `git clone https://github.com/thomsirveaux01/markit.git`
   `~/Library/CloudStorage/Dropbox/Github/markit-<slug>` (private repo; HTTPS; the Mac's keychain
   holds the credentials).
2. `cd` in; `git checkout -b bionic/<slug>`. Work only on that branch.
3. Read this file, then `docs/harness-dosbox.md` before any container work.

## Hard NEVERs (stream separation — absolute)
- **`rules.md`: never read, never write.** It is the main agent's law file: gitignored, **not in
  this repo**, absent from your checkout. Code comments and docs reference it ("see rules.md") —
  those point at the main agent's file; your law is this file plus the harness docs. If you are
  ever pointed at a `rules.md` (e.g. in the main repo's directory), do not open it.
- **Main repo** at `~/Library/CloudStorage/Dropbox/Github/markit`: never write, never check out or
  move its branches. **One read-only exception:** copy base disk images out of its `disks/` folder
  (see Containers).
- **Main agent's containers** (`dosbox-test`, `dos622-test`, `bionic-dos`, `bionic-gfm`) and their
  disk images: never touch.
- **VMs (86Box): never.** You will never be given access. If a step needs a VM (cycle-accurate
  timing, specific adapter behaviour), park it: record it under `PARKED-VM` in your handoff with
  enough detail for the main agent to run it, and continue with container-only work.
- Never push to `main`, never merge, never deploy, never touch `markit35.DSK` or any floppy in the
  main repo.
- **Skills** in `~/.lmstudio/skills/`: read freely (shared read-only), never modify.
- **Main-agent-owned docs** (`docs/harness-*.md`, `docs/features-0.9.md`, `docs/comment-practices.md`,
  this file): never edit. Found an error? Note it in your handoff.

## Environment
- Host: macOS. Containers: Apple `container` CLI — **not Docker**.
- Remote: `origin` = `https://github.com/thomsirveaux01/markit.git` (HTTPS). Push your branch only:
  `git push origin bionic/<slug>`.
- Reference docs **in your checkout** (read when relevant):
  - `docs/harness-dosbox.md` — container runtime, input, builds, measurement. It describes the main
    agent's containers; replicate the setup in yours, adapting names/paths.
  - `docs/comment-practices.md` — the comment standard.
  - `docs/features-0.9.md` — feature context (F1–F7).
- **Skills** in `~/.lmstudio/skills/` — read when doing DOS/FPC/video work, and cite them:
  `fpc-dos`, `msdos-command-line`, `msdos-programming`, `pc-video-adapters`, `realmode-pc`. A skill
  citation is not a verification: second source, or measure.

## Containers (yours alone)
- Create your own container with a task-unique name (`<slug>-dos`); manage its lifecycle yourself.
- **Base disk:** the DOS 3.3 base VHD in the main repo's `disks/` folder (currently
  `disks/322-base-mouse.vhd`). Your clone contains **no disk images** (gitignored) — copy the VHD
  from the main repo into your container and work on the copy. The file in `disks/` is a read-only
  master: never write it.
- **Test builds go on the B: floppy; run from B:. Never A:** — A: is the main agent's. (Start from
  a copy of `disks/BLANK.DSK`.)
- Tear your container down when done, or say in your handoff that it stays up and why.

## Code & comments
Follow `docs/comment-practices.md`: comments explain *why*; cite skills/docs for DOS/video facts;
no archaeology.

## Handoff file (your compaction artifact)
Maintain `docs/merge-back-<slug>.md` **in your checkout**. Update it at task completion, when
parking work, and **before your context runs low**. Contents: what was done (commit range) · key
decisions · current state · uncommitted work · `PARKED-VM` items · a **RULES.MD CHANGES** section —
the exact `rules.md` edits the main agent should make. You never touch `rules.md`; the main agent
applies them when integrating your branch.

## Definition of done
Work committed + pushed on `bionic/<slug>` · handoff file updated · container torn down (or noted)
· anything VM-dependent parked under `PARKED-VM`.
