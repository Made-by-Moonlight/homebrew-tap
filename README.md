# Made by Moonlight Homebrew tap

Homebrew loads nothing from a tap other than its own until you trust it. Do this
once per machine, before you install anything below:

```sh
brew trust made-by-moonlight/tap
```

## Ninox

Install the development version from the Ninox `main` branch:

```sh
brew install --HEAD made-by-moonlight/tap/ninox-gui
brew install --HEAD made-by-moonlight/tap/ninox-tui
```

Both formulae build from source and support macOS and Linux. Install either
or both. The GUI formula installs the executable, not a macOS app bundle.
The TUI also provides `nx`. Ninox creates its shared `ninox` shim on first
run. Upgrade with `brew upgrade --fetch-HEAD ninox-gui ninox-tui` (omitting
any formula you did not install), rather than `ninox update`.

See the [Ninox repository](https://github.com/Made-by-Moonlight/ninox) for
documentation and the Rust toolchain version required by the branch.

The `ninox-app` macOS cask is generated from the latest tagged Ninox release
after its `Ninox.app.zip` asset is published. It installs the app in
Applications. The bundle is ad-hoc signed and is not notarized.

## Plumage

[Plumage](https://github.com/Made-by-Moonlight/plumage) for Linux (x86_64) and
macOS (Apple silicon). Not every release is built for macOS, so a Mac may be on an
older version than Linux:

```sh
brew install made-by-moonlight/tap/plumage         # command line and roost
brew install made-by-moonlight/tap/plumage-server  # the board's server
brew install --cask made-by-moonlight/tap/plumage-app  # macOS desktop app
brew install made-by-moonlight/tap/plumage-desktop  # Linux desktop app
brew install made-by-moonlight/tap/plumage-tray    # plumes in the top bar, Linux only for now
```

The Linux app uses your system's GTK 3 and needs glibc 2.35 or newer. Most desktops
do not search Homebrew for applications, so put Plumage in your launcher once:

```sh
install -d ~/.local/share/applications && ln -sf "$(brew --prefix)"/share/applications/com.madebymoonlight.plumage*.desktop ~/.local/share/applications/
```

That adds the app and, from releases after 0.3.0, "Start Plumage", for whichever of
`plumage-desktop` and `plumage-tray` is installed; run it again after you install the
other. A link you made earlier stays good. Upgrades keep the links working. Delete them
when you uninstall: `rm ~/.local/share/applications/com.madebymoonlight.plumage*.desktop`.

`plumage-desktop` and `plumage-tray` come with Plumage releases after 0.2.0. To
have plumes in the bar now and at every login, run `brew services start plumage-tray`.

"Quit Plumage" in its menu stops the roost with every session, this machine's board
server and the icon. No work is lost, and plumes stay paused or running as they are. What
starts at login still does at the next one. "Start Plumage" in the launcher starts what
is installed again, and so does the app, which offers it when the server is stopped.
A server on another machine, or a roost or server you started by hand, is left alone.
(Up to 0.3.0, quitting takes away only the icon.)

Plumes need an agent harness. Choose the ones a machine needs; each is its own
package, can be added or removed at any time, and needs one login per machine:

| Harness | Install | Log in |
|---|---|---|
| Claude | `brew install made-by-moonlight/tap/plumage-claude` | `"$(brew --prefix)/opt/plumage-claude/libexec/login"` |
| Codex | `brew install made-by-moonlight/tap/plumage-codex` | `"$(brew --prefix)/opt/plumage-codex/libexec/login"` |
| OpenCode | `brew install opencode` | `opencode auth login` |
| Antigravity | `brew install --cask antigravity-cli` | `agy login` |

On a machine without a browser, the Claude login shows an address to open anywhere
and asks for the code you get there. Add `--device-auth` to the Codex login, after
allowing device codes in ChatGPT's security settings, or `--no-browser` to `agy login`.

`plumage-claude` and `plumage-codex` come with Plumage 0.2.0 and later. They
hold the versions that Plumage was tested with: about 170 MB to download and
400 MB on disk each, fetched from npm by your machine, because Plumage does not
redistribute them. Only Plumage uses them. They add no `claude`, `codex` or
`node` command and leave yours alone, but share their logins and settings. They
never update themselves; `brew upgrade` does, when Plumage was tested with a
newer version.

Installing starts nothing. `plumage-server` and `plumage` (the roost, which runs
this machine's plumes) are separate services:

```sh
brew services start plumage-server  # start it now and at every login
brew services run plumage-server    # start it now only
brew services stop plumage-server   # stop it, and no longer start it at login
```

Start the server, then `plumage`, the same way. After a login, a restart or a crash
the roost is as you left it: paused stays paused, and otherwise its plumes carry on.

The roost notices a harness that you install or remove, without a restart. A
service does not see your shell's `PATH`, only Homebrew's programs and the
system's. If build tools, or harnesses you installed in another way, are
elsewhere, write it down; `brew info plumage` shows the commands.

To upgrade, run `brew upgrade plumage plumage-server`, then stop each service
and run or start it again: the server first, then the roost, because an older
server may not understand a newer roost. (`brew services restart` also works, but on Linux it
makes a service that you only ran start at every login.)

Before you upgrade or remove a harness, run `plumage pause`, and `plumage resume`
afterwards. Without that, a session that is running may break off and start again.

To uninstall, stop every service, then run
`brew uninstall plumage plumage-server plumage-tray plumage-desktop plumage-app plumage-claude plumage-codex`,
leaving out what you do not have, and `brew autoremove` for the Node they used. The board stays in
`$(brew --prefix)/var/plumage-server`, and plumes and their work stay in
`~/.local/share/plumage`. Delete those folders if you no longer want them.

`scripts/write-plumage.py` writes these packages; the daily workflow runs it for
the latest published release after checking its files against its `SHA256SUMS`.
Macs get the newest release that has files for them.
A harness package is a manifest and a lockfile with a checksum for everything npm
fetches. They are kept, tested and versioned in the
[Plumage repository](https://github.com/Made-by-Moonlight/plumage/tree/main/crates/client/adapters/acp/bundles),
so do not change them here.
