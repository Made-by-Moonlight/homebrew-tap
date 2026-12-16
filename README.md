# Made by Moonlight Homebrew tap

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
macOS (Apple silicon), from its first release on:

```sh
brew install made-by-moonlight/tap/plumage         # command line and roost
brew install made-by-moonlight/tap/plumage-server  # the board's server
brew install --cask made-by-moonlight/tap/plumage-app  # macOS desktop app
```

Installing starts nothing. `plumage-server` and `plumage` (the roost, which runs
this machine's plumes) are separate services:

```sh
brew services run plumage-server    # start it now
brew services start plumage-server  # start it now and at every login
brew services stop plumage-server   # stop it, and no longer start it at login
```

A service does not see your shell's `PATH`, so the roost cannot find harnesses
until you write it down; `brew info plumage` shows the commands.

To upgrade, run `brew upgrade plumage plumage-server`, then stop each service
and run or start it again: the server first, then the roost, because an older
server may not understand a newer roost. (`brew services restart` also works, but on Linux it
makes a service that you only ran start at every login.)

To uninstall, stop both services, then run
`brew uninstall plumage plumage-server plumage-app`. The board stays in
`$(brew --prefix)/var/plumage-server`, and plumes and their work stay in
`~/.local/share/plumage`. Delete those folders if you no longer want them.

`scripts/write-plumage.py` writes these packages; the daily workflow runs it for
the latest published release after checking its files against its `SHA256SUMS`.
