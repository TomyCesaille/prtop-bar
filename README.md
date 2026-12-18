# PrtopBar

[prtop](https://github.com/TomyCesaille/prtop) in the macOS menu bar. Your GitLab
merge requests and GitHub pull requests, from review to production, one glance
away: no terminal to keep open, started at login, back on its own after a crash.

![The PrtopBar popover: merge requests grouped by whose move it is, changes not seen yet highlighted](docs/popover-light.png)

## The menu bar item

![The menu bar item in each of its states](docs/menu-bar-light.png)

| Shows | Means |
|---|---|
| `pr▮ 11` | 11 open merge requests, none on you |
| `pr▮ 11 !2` | 2 of them are on you: mergeable without auto-merge, conflicts, a failed pipeline… |
| a dot on `pr▮` | something changed since you last opened the popover |
| ⚡︎ in place of `pr▮` | a forge does not answer; its merge requests are missing |
| ⚠︎ in place of `pr▮` | prtop itself failed; the counts are the last good ones |

Every state differs in shape, never in colour alone. Hover the item for a one-line
summary: `2 on you · 1 to look at · 7 waiting · 1 running · 2 to production`.

## The popover

Click the item, or press ⌃⌥P from anywhere. When the item is hidden, ⌃⌥P drops
the popover from the top of the screen. An item hides when the menu bar is full
(a notch leaves little room), when PrtopBar is not allowed under **System
Settings › Menu Bar**, or when a menu bar manager hides it: some hide every app
they have not listed yet, so quit and reopen the manager once PrtopBar runs, then
file PrtopBar on its shown side.

- Merge requests group by whose move it is, as prtop's marks say: **On you** (`!`),
  **To look at** (`?`), **Waiting on others** (`~`), **Running** (`.`), then the
  merged ones **On the way to production**.
- A stacked merge request, one that merges into another's branch, sits right
  under that one behind an elbow, as in prtop's table. When the two belong to
  different groups, each stays in its own.
- **Since you last looked** lists, on top, each merge request that changed since
  you last opened the popover, before and after: `👀 awaiting review → ✅ mergeable`,
  `✅ mergeable → ⏳ pipeline running  merged`. Its row below carries a dot and a
  tint. Closing the popover marks everything seen.
- Click a row to open the merge request. On an `awaiting prod trigger` row, click
  the status to open the production trigger. Right-click for the task, or to copy
  the link, the `repo!number` or the title.
- ↑ ↓ move through the rows, Return opens one, ⌘R fetches now.
- Drag the popover away from the menu bar to keep it open as a window.

## Banners

When an open merge request turns to you, a banner says so: `web!1931 · ✅ mergeable`.
Clicking it opens the merge request. More than three at once share one banner.
A merge request on auto-merge reads as running, not on you, so it never raises
one. Turn banners and their sound on or off from the bell and the gear menu.

## Install

PrtopBar needs macOS 14 or later, a prtop with `--json` set up and signed in to
your forges, and a Swift 6 toolchain: Xcode or the Command Line Tools
(`xcode-select --install`).

```bash
scripts/install.sh
```

It builds `PrtopBar.app` into `~/Applications` and adds a login agent,
`~/Library/LaunchAgents/io.github.tomycesaille.PrtopBar.plist`, that starts it at
every login and restarts it if it crashes. **Quit PrtopBar** from the gear menu
keeps it quit until the next login. `scripts/uninstall.sh` removes the app, the
agent and the saved state.

## Settings

The gear menu sets the fetch interval (30 seconds by default), the banners, their
sound and the ⌃⌥P shortcut.

PrtopBar runs `prtop --json` through `/bin/sh`, with the PATH of your login shell,
so it finds prtop, `glab` and `gh` where your terminal does. To run another
prtop, set the command from the gear menu, or:

```bash
defaults write io.github.tomycesaille.PrtopBar prtopCommand 'uv run --project ~/src/prtop prtop'
```

prtop shares a fetch with any other prtop run within 10 seconds of it, so a
live view or a `prtop watch` running beside PrtopBar adds few calls to the forges.

PrtopBar keeps the latest report and what you have seen of it in
`~/Library/Application Support/PrtopBar/state.json`, so a restart neither
forgets the counts nor raises a banner again.

## Develop

```bash
swift build
swift test
.build/debug/PrtopBar --demo             # prtop's made-up merge requests, one step per fetch
.build/debug/PrtopBar --snapshot docs    # redraws the images above
```

[AGENTS.md](AGENTS.md) describes the layout and the rules the code holds to.
