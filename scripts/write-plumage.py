#!/usr/bin/env python3
"""Write Plumage's formulae and cask from the checksums of a release.

Usage: write-plumage.py VERSION SHA256SUMS [--url FOLDER] [--tap TAP]

SHA256SUMS holds one line for each file of the release, as sha256sum writes it.
--url and --tap are for trying out a build that is not published.
"""
import argparse
import re
from pathlib import Path

HOMEPAGE = "https://github.com/Made-by-Moonlight/plumage"
ROOT = Path(__file__).resolve().parent.parent

parser = argparse.ArgumentParser()
parser.add_argument("version")
parser.add_argument("sums", type=Path)
parser.add_argument("--url", default=f"{HOMEPAGE}/releases/download/v#{{version}}")
parser.add_argument("--tap", default="made-by-moonlight/tap")
args = parser.parse_args()

if not re.fullmatch(r"\d+\.\d+\.\d+", args.version):
    raise SystemExit("invalid release version")
sums = {}
for line in args.sums.read_text().splitlines():
    found = re.fullmatch(r"([0-9a-f]{64}) [ *](\S+)", line)
    if not found:
        raise SystemExit(f"invalid checksum line: {line!r}")
    sums[found[2]] = found[1]


def sha(name):
    if name not in sums:
        raise SystemExit(f"no checksum for {name}")
    return sums[name]


def archive(target):
    sum_of_archive = sha(f"plumage-{args.version}-{target}.tar.gz")
    folder = args.url.replace("#{version}", args.version)
    return f'''url "{folder}/plumage-{args.version}-{target}.tar.gz"
    sha256 "{sum_of_archive}"'''


DOWNLOADS = f'''  if OS.mac?
    {archive("aarch64-apple-darwin")}
  else
    {archive("x86_64-unknown-linux-gnu")}
  end
'''

PLATFORMS = '''  on_macos do
    depends_on arch: :arm64
  end

  on_linux do
    depends_on arch: :x86_64
  end
'''

PLUMAGE = f'''class Plumage < Formula
  desc "Command-line client and agent runner for the Plumage swarm orchestrator"
  homepage "{HOMEPAGE}"
{DOWNLOADS}  license "MIT"

{PLATFORMS}
  def install
    bin.install "plumage", "plumage-roost", "plumage-relay"
  end

  def caveats
    settings = "#{{ENV.fetch("HOMEBREW_USER_CONFIG_HOME", "~/.homebrew")}}/services"
    agent = "\\n  printf 'SSH_AUTH_SOCK=%s\\\\n' \\"$SSH_AUTH_SOCK\\" >> #{{settings}}/plumage.env" if OS.linux?
    <<~EOS
      The roost runs this machine's plumes, and needs a Plumage server:
        brew install {args.tap}/plumage-server

      A service does not see your shell's PATH. In a terminal where your
      harnesses and build tools work, write it down for the roost. Do this
      again, and restart the roost, when it changes:
        mkdir -p #{{settings}}
        printf 'PATH=%s\\\\n' "$PATH" > #{{settings}}/plumage.env#{{agent}}
        chmod 600 #{{settings}}/plumage.env
      If you set PLUMAGE_SERVER, PLUMAGE_HOME or XDG_DATA_HOME, add them too.
      The log, #{{var}}/log/plumage-roost.log, says which harnesses it found.

      brew services run plumage      starts the roost now
      brew services start plumage    starts it now and at every login
      brew services stop plumage     stops it and every agent it started

      Upgrade the server first, and stop it and run or start it again. Then do
      the same with the roost; its plumes carry on.
      Stop it before you uninstall. Your plumes and their work stay in
        ~/.local/share/plumage
    EOS
  end

  service do
    run [opt_bin/"plumage-roost", "--relay", opt_bin/"plumage-relay"]
    keep_alive successful_exit: false
    restart_delay 5
    stop_timeout 60
    environment_variables PATH: std_service_path_env
    log_path var/"log/plumage-roost.log"
    error_log_path var/"log/plumage-roost.log"
  end

  test do
    assert_equal "plumage-relay #{{version}}", shell_output("#{{bin}}/plumage-relay --version").strip
    ENV["PLUMAGE_HOME"] = testpath/"home"
    assert_match "no roost is running", shell_output("#{{bin}}/plumage plumes 2>&1", 1)
    log = testpath/"roost.log"
    roost = spawn bin/"plumage-roost", "--server", "http://127.0.0.1:#{{free_port}}", [:out, :err] => log.to_s
    begin
      50.times do
        break if (testpath/"home/run/ask.sock").exist?

        sleep 0.2
      end
      assert_match "no plumes here yet", shell_output("#{{bin}}/plumage plumes")
    ensure
      Process.kill "TERM", roost
      Process.wait roost
    end
    assert_predicate $CHILD_STATUS, :success?
    assert_match "running 0 plumes", log.read
  end
end
'''

SERVER = f'''class PlumageServer < Formula
  desc "Board server for the Plumage swarm orchestrator"
  homepage "{HOMEPAGE}"
{DOWNLOADS}  license "MIT"

  depends_on "{args.tap}/plumage" => :test

{PLATFORMS}
  def install
    bin.install "plumage-server"
  end

  def caveats
    <<~EOS
      The server listens on 127.0.0.1:7457, for this machine only. It trusts
      every program that can reach it.

      brew services run plumage-server      starts it now
      brew services start plumage-server    starts it now and at every login
      brew services stop plumage-server     stops it

      After an upgrade, stop it and run or start it again, before you do the
      same with any roost that uses it. Stop it before you uninstall.
      The board stays in this folder; copy all of it as a backup:
        #{{var}}/plumage-server
    EOS
  end

  service do
    run [opt_bin/"plumage-server", "--listen", "127.0.0.1:7457",
         "--database", "sqlite://#{{var}}/plumage-server/plumage.db"]
    keep_alive true
    restart_delay 5
    working_dir var/"plumage-server"
    log_path var/"log/plumage-server.log"
    error_log_path var/"log/plumage-server.log"
  end

  test do
    address = "127.0.0.1:#{{free_port}}"
    ENV["PLUMAGE_SERVER"] = "http://#{{address}}"
    plumage = formula_opt_bin("{args.tap}/plumage")/"plumage"
    command = [bin/"plumage-server", "--listen", address, "--database", "sqlite://#{{testpath}}/board.db"]
    2.times do |start|
      server = spawn(*command.map(&:to_s))
      begin
        50.times do
          break if quiet_system plumage, "board"

          sleep 0.2
        end
        system plumage, "add", "try-it", "--title", "Try it", "--outcome", "It was tried" if start.zero?
        assert_match "It was tried", shell_output("#{{plumage}} show try-it")
      ensure
        Process.kill "TERM", server
        Process.wait server
      end
    end
  end
end
'''

CASK = f'''cask "plumage-app" do
  version "{args.version}"
  sha256 "{sha("Plumage.app.zip")}"

  url "{args.url}/Plumage.app.zip"
  name "Plumage"
  desc "Desktop board for the Plumage swarm orchestrator"
  homepage "{HOMEPAGE}"

  depends_on arch: :arm64
  depends_on macos: :monterey

  app "Plumage.app"

  zap trash: "~/Library/Containers/com.madebymoonlight.plumage"

  caveats <<~EOS
    Plumage shows the board of a server on this Mac, at 127.0.0.1:7457:
      brew install {args.tap}/plumage-server
      brew services run plumage-server

    It is signed, but not by an Apple developer account, so macOS blocks the
    first start. Allow it in System Settings > Privacy & Security.
  EOS
end
'''

(ROOT / "Formula").mkdir(exist_ok=True)
(ROOT / "Casks").mkdir(exist_ok=True)
(ROOT / "Formula/plumage.rb").write_text(PLUMAGE)
(ROOT / "Formula/plumage-server.rb").write_text(SERVER)
(ROOT / "Casks/plumage-app.rb").write_text(CASK)
