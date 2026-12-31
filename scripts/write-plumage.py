#!/usr/bin/env python3
"""Write Plumage's formulae and cask from the checksums of a release.

Usage: write-plumage.py VERSION SHA256SUMS [--macos VERSION SHA256SUMS] [--url FOLDER] [--tap TAP]

SHA256SUMS holds one line for each file of the release, as sha256sum writes it.
Releases up to 0.2.0 have no top bar entry and no Linux app, so neither is written then.
Not every release has files for macOS. --macos names the newest one that has, and Macs stay on
it. Without --macos they get VERSION if it has files for them, and otherwise nothing.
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
parser.add_argument("--macos", nargs=2, metavar=("VERSION", "SHA256SUMS"))
parser.add_argument("--url", default=f"{HOMEPAGE}/releases/download/v#{{version}}")
parser.add_argument("--tap", default="made-by-moonlight/tap")
args = parser.parse_args()


def read_sums(version, file):
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise SystemExit("invalid release version")
    read = {}
    for line in file.read_text().splitlines():
        found = re.fullmatch(r"([0-9a-f]{64}) [ *](\S+)", line)
        if not found:
            raise SystemExit(f"invalid checksum line: {line!r}")
        read[found[2]] = found[1]
    return read


sums = read_sums(args.version, args.sums)
mac_version, mac_sums = args.version, sums
if args.macos:
    mac_version = args.macos[0]
    mac_sums = read_sums(mac_version, Path(args.macos[1]))
FOR_MACS = bool(args.macos) or f"plumage-{mac_version}-aarch64-apple-darwin.tar.gz" in mac_sums


def sha(name, among=sums):
    if name not in among:
        raise SystemExit(f"no checksum for {name}")
    return among[name]


def archive(target, version, among):
    file = f"plumage-{version}-{target}.tar.gz"
    folder = args.url.replace("#{version}", version)
    return f'''url "{folder}/{file}"
    sha256 "{sha(file, among)}"'''


def linux_archive(package):
    folder = args.url.replace("#{version}", args.version)
    file = f"{package}-{args.version}-x86_64-unknown-linux-gnu.tar.gz"
    return f'''  url "{folder}/{file}"
  sha256 "{sha(file)}"
'''


LINUX_ONLY = '''  depends_on arch: :x86_64
  depends_on :linux
'''

PLATFORMS = '''  on_macos do
    depends_on arch: :arm64
  end

  on_linux do
    depends_on arch: :x86_64
  end
'''

if FOR_MACS:
    DOWNLOADS = f'''  if OS.mac?
    {archive("aarch64-apple-darwin", mac_version, mac_sums)}
  else
    {archive("x86_64-unknown-linux-gnu", args.version, sums)}
  end
'''
    PROGRAMS_RUN_ON = PLATFORMS
    CLIENT_NEEDS = f'  depends_on "git-lfs"\n\n{PLATFORMS}'.replace(
        "    depends_on arch: :x86_64\n", '    depends_on arch: :x86_64\n    depends_on "bubblewrap"\n')
else:
    DOWNLOADS = linux_archive("plumage")
    PROGRAMS_RUN_ON = LINUX_ONLY
    CLIENT_NEEDS = LINUX_ONLY.replace("  depends_on :linux\n", '  depends_on "bubblewrap"\n  depends_on "git-lfs"\n  depends_on :linux\n')

NODE = "node@24"


def keep_unit(package, condition=""):
    """A copy of the service that Homebrew writes, for when Plumage starts it without Homebrew.

    It also reads the settings that Homebrew's services take from the user, which may have changed
    since the package was installed. The programs use it only if systemd does not know the service.
    """
    return f'''    (libexec/"services").mkpath
    (libexec/"services/#{{service_name}}.service").write <<~EOS{condition}
      #{{service.to_systemd_unit.chomp}}
      EnvironmentFile=-%h/.homebrew/services/{package}.env
      EnvironmentFile=-%E/homebrew/services/{package}.env
    EOS
'''


# The programs learn from this, and from nothing else, which services they may stop and start.
SERVICES = '''    packages = { "server" => "plumage-server", "roost" => "plumage", "icon" => "plumage-tray" }
    services = packages.map do |program, package|
      unit = "#{service_name.sub(name, package)}.service"
      "#{program}=#{HOMEBREW_PREFIX}/opt/#{package}/libexec/services/#{unit}"
    end.join(":")
'''


class Harness:
    def __init__(self, name, title, command, licence, login_without_browser):
        self.name, self.title, self.command = name, title, command
        self.licence, self.login_without_browser = licence, login_without_browser
        self.package = f"plumage-{name}"
        found = [file for file in sums if re.fullmatch(rf"{self.package}-\d+(\.\d+)*(-\d+)?\.tar\.gz", file)]
        if len(found) != 1:
            raise SystemExit(f"expected one {self.package} archive, found {found}")
        self.archive = found[0]


HARNESSES = [
    Harness("claude", "Claude", "claude-agent-acp", ":cannot_represent",
            "It shows an address to open anywhere, and asks for the code you get there."),
    Harness("codex", "Codex", "codex-acp", '"Apache-2.0"',
            "Without a browser on this machine, add --device-auth to that command."),
]
INSTALLS = [(harness.name, f"{args.tap}/{harness.package}") for harness in HARNESSES]
INSTALLS += [("opencode", "opencode"), ("antigravity", "--cask antigravity-cli")]
LOGINS = {harness.name: f"#{{HOMEBREW_PREFIX}}/opt/{harness.package}/libexec/login" for harness in HARNESSES}
LOGINS |= {"opencode": "opencode auth login", "antigravity": "agy login"}
TABLE = "\n".join(f"""        {name}:
          brew install {package}
          {LOGINS[name]}""" for name, package in INSTALLS)
NO_BROWSER = "--device-auth for codex, or --no-browser for antigravity,"

PLUMAGE = f'''class Plumage < Formula
  desc "Command-line client and agent runner for the Plumage swarm orchestrator"
  homepage "{HOMEPAGE}"
{DOWNLOADS}  license "MIT"

{CLIENT_NEEDS}
  def install
    bin.install "plumage", "plumage-roost", "plumage-relay"
{keep_unit("plumage", " if OS.linux?")}  end

  def caveats
    settings = "#{{ENV.fetch("HOMEBREW_USER_CONFIG_HOME", "~/.homebrew")}}/services"
    agent = "\\n  printf 'SSH_AUTH_SOCK=%s\\\\n' \\"$SSH_AUTH_SOCK\\" >> #{{settings}}/plumage.env" if OS.linux?
    <<~EOS
      The roost runs this machine's plumes, and needs a Plumage server:
        brew install {args.tap}/plumage-server

      Plumes need an agent harness. Install at least one, at any time; the roost
      finds it without a restart. Then log in to it, once on each machine:
{TABLE}
      Add {NO_BROWSER}
      to log in where there is no browser.

      A service does not see your shell's PATH, only Homebrew's programs and the
      system's. If your build tools, or harnesses you installed in another way,
      are elsewhere, write your PATH down for the roost in a terminal where they
      work. Do this again, and restart the roost, when it changes:
        mkdir -p #{{settings}}
        printf 'PATH=%s\\\\n' "$PATH" > #{{settings}}/plumage.env#{{agent}}
        chmod 600 #{{settings}}/plumage.env
      If you set PLUMAGE_SERVER, PLUMAGE_HOME or XDG_DATA_HOME, add them too.
      The log, #{{var}}/log/plumage-roost.log, says which harnesses it found.

      brew services start plumage    starts the roost now and at every login
      brew services run plumage      starts it now only
      brew services stop plumage     stops it and every agent it started

      Upgrade the server first, and stop it and run or start it again. Then do
      the same with the roost; its plumes carry on.
      Stop it before you uninstall. Your plumes and their work stay in
        ~/.local/share/plumage
    EOS
  end

  service do
    run [opt_bin/"plumage-roost", "--relay", opt_bin/"plumage-relay", "--packages", HOMEBREW_PREFIX/"opt"]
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



def harness_formula(harness):
    folder = args.url.replace("#{version}", args.version)
    return f'''class {"".join(word.capitalize() for word in harness.package.split("-"))} < Formula
  desc "{harness.title} harness, in the version that Plumage was tested with"
  homepage "{HOMEPAGE}"
  url "{folder}/{harness.archive}"
  sha256 "{sha(harness.archive)}"
  license {harness.licence}

  depends_on "{NODE}"

{PLATFORMS}
  preserve_rpath
  allow_network_access! :build

  def install
    system "npm", "ci", "--ignore-scripts", "--no-audit", "--no-fund", "--cache=#{{buildpath}}/.npm"
    libexec.install Dir["*"]
    libexec.install_symlink formula_opt_bin("{NODE}")/"node"
  end

  def caveats
    <<~EOS
      Only Plumage uses this. It does not touch a {harness.title} you installed yourself,
      but it uses the same login. If there is none on this machine yet, log in:
        #{{opt_libexec}}/login
      {harness.login_without_browser}

      A running roost finds it without a restart. Run `plumage pause` before you
      upgrade or uninstall it, and `plumage resume` afterwards.
    EOS
  end

  test do
    ENV["HOME"] = testpath
    ENV["PATH"] = "/usr/bin:/bin"
    hello = {{ jsonrpc: "2.0", id: 1, method: "initialize",
              params: {{ protocolVersion: 1, clientCapabilities: {{}} }} }}
    IO.popen([opt_libexec/"{harness.command}"], "r+") do |harness|
      harness.puts JSON.generate(hello)
      answer = JSON.parse(harness.gets)
      assert_equal 1, answer.dig("result", "protocolVersion")
      assert_equal version.to_s[/^[^-]+/], answer.dig("result", "agentInfo", "version")
      Process.kill "KILL", harness.pid
    end
    assert_match "Usage: {harness.name}", shell_output("#{{opt_libexec}}/login --help 2>&1")
    refute_path_exists HOMEBREW_PREFIX/"bin/{harness.command}"
  end
end
'''


SERVER = f'''class PlumageServer < Formula
  desc "Board server for the Plumage swarm orchestrator"
  homepage "{HOMEPAGE}"
{DOWNLOADS}  license "MIT"

  depends_on "{args.tap}/plumage" => :test

{PROGRAMS_RUN_ON}
  def install
    bin.install "plumage-server"
    (var/"plumage-server").mkpath
{keep_unit("plumage-server", " if OS.linux?")}  end

  def caveats
    <<~EOS
      The server listens on 127.0.0.1:7457, for this machine only. It trusts
      every program that can reach it.

      brew services start plumage-server    starts it now and at every login
      brew services run plumage-server      starts it now only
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


APP_ID = "com.madebymoonlight.plumage"
LAUNCHER = f'''        install -d ~/.local/share/applications && ln -sf #{{HOMEBREW_PREFIX}}/share/applications/{APP_ID}*.desktop ~/.local/share/applications/'''
NO_LAUNCHER = f"rm ~/.local/share/applications/{APP_ID}*.desktop"


def absolute(entry, command, icon):
    """Desktops know neither Homebrew's programs nor its icons by name."""
    return f'''inreplace "share/applications/{entry}.desktop" do |s|
      s.gsub!(/^Exec=.*$/, "Exec=#{{opt_bin}}/{command}")
      s.gsub!(/^Icon=.*$/, "Icon=#{{opt_share}}/icons/hicolor/256x256/apps/{icon}.png")
    end'''


def tray_formula():
    return f'''class PlumageTray < Formula
  desc "Shows this machine's Plumage plumes in the desktop's top bar"
  homepage "{HOMEPAGE}"
{linux_archive("plumage-tray")}  license "MIT"

{LINUX_ONLY}
  def install
    libexec.install "plumage-tray"
{SERVICES}    (bin/"plumage-tray").write_env_script libexec/"plumage-tray", PLUMAGE_SERVICES: services
{keep_unit("plumage-tray")}    return unless File.directory?("share")

    {absolute(f"{APP_ID}.start", "plumage-tray --start", f"{APP_ID}.start")}
    share.install Dir["share/*"]
  end

  def start_entry = share/"applications/{APP_ID}.start.desktop"

  def caveats
    settings = "#{{ENV.fetch("HOMEBREW_USER_CONFIG_HOME", "~/.homebrew")}}/services"
    text = <<~EOS
      brew services start plumage-tray    shows Plumage now and at every login
      brew services stop plumage-tray     takes it away, also at the next login

      GNOME shows such icons only with its AppIndicator extension.

      If you set PLUMAGE_SERVER, PLUMAGE_HOME or XDG_DATA_HOME for the roost,
      add the same lines to #{{settings}}/plumage-tray.env
      The log is #{{var}}/log/plumage-tray.log
    EOS
    return text unless start_entry.exist?

    text + <<~EOS

      "Quit Plumage" in its menu stops the roost, this machine's board server and the
      icon. No work is lost, and what starts at login still does. "Start Plumage" in
      your launcher starts them again. Put it there, next to the app if you have that,
      with this command, once; upgrades keep it working:
{LAUNCHER}
      Delete the links when you uninstall this and the app:
        {NO_LAUNCHER}
    EOS
  end

  service do
    run [opt_bin/"plumage-tray"]
    keep_alive successful_exit: false
    process_type :interactive
    restart_delay 5
    environment_variables PATH: std_service_path_env
    log_path var/"log/plumage-tray.log"
    error_log_path var/"log/plumage-tray.log"
  end

  test do
    assert_equal "plumage-tray #{{version}}", shell_output("#{{bin}}/plumage-tray --version").strip
    if start_entry.exist?
      assert_path_exists start_entry.read[/^Exec=(\\S+) --start$/, 1]
      assert_path_exists start_entry.read[/^Icon=(.*)$/, 1]
    end
    ENV["PLUMAGE_HOME"] = testpath/"home"
    ENV["PLUMAGE_SERVER"] = "http://127.0.0.1:#{{free_port}}"
    ENV["DBUS_SESSION_BUS_ADDRESS"] = "unix:path=#{{testpath}}/no-bus"
    log = testpath/"tray.log"
    tray = spawn bin/"plumage-tray", [:out, :err] => log.to_s
    begin
      sleep 5
      assert_nil Process.wait(tray, Process::WNOHANG)
      assert_match "no roost is running", log.read
    ensure
      Process.kill "TERM", tray
      Process.wait tray
    end
  end
end
'''


def desktop_formula():
    return f'''class PlumageDesktop < Formula
  desc "Desktop board for the Plumage swarm orchestrator, for Linux"
  homepage "{HOMEPAGE}"
{linux_archive("plumage-desktop")}  license "MIT"

{LINUX_ONLY}
  def install
    libexec.install "plumage-desktop", "data", "lib"
{SERVICES}    (bin/"plumage-desktop").write_env_script libexec/"plumage-desktop", PLUMAGE_SERVICES: services
    {absolute(APP_ID, "plumage-desktop", APP_ID)}
    share.install Dir["share/*"]
  end

  def caveats
    <<~EOS
      Most desktops do not search Homebrew for applications. Put Plumage in your
      launcher with this command, once; upgrades keep it working:
{LAUNCHER}
      Delete the links when you uninstall this and plumage-tray:
        {NO_LAUNCHER}

      It uses your system's own libraries: GTK 3, EGL and glibc 2.35 or newer. If it
      does not open, install them with your system's package manager: libgtk-3-0,
      libegl1 and libgles2 on Debian and Ubuntu, gtk3 and libglvnd elsewhere.

      It shows the board of a server on this machine, at 127.0.0.1:7457, and says
      so if it cannot reach one:
        brew install {args.tap}/plumage-server
        brew services start plumage-server
    EOS
  end

  test do
    assert_path_exists libexec/"data/icudtl.dat"
    entry = (share/"applications/{APP_ID}.desktop").read
    assert_path_exists entry[/^Exec=(.*)$/, 1]
    assert_path_exists entry[/^Icon=(.*)$/, 1]
    refute_match "not found", shell_output("ldd #{{libexec}}/plumage-desktop")
  end
end
'''


def cask():
    return f'''cask "plumage-app" do
  version "{mac_version}"
  sha256 "{sha("Plumage.app.zip", mac_sums)}"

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
      brew services start plumage-server

    It is signed, but not by an Apple developer account, so macOS blocks the
    first start. Allow it in System Settings > Privacy & Security.
  EOS
end
'''

(ROOT / "Formula").mkdir(exist_ok=True)
(ROOT / "Casks").mkdir(exist_ok=True)
(ROOT / "Formula/plumage.rb").write_text(PLUMAGE)
(ROOT / "Formula/plumage-server.rb").write_text(SERVER)
if FOR_MACS:
    (ROOT / "Casks/plumage-app.rb").write_text(cask())
else:
    (ROOT / "Casks/plumage-app.rb").unlink(missing_ok=True)
for harness in HARNESSES:
    (ROOT / f"Formula/{harness.package}.rb").write_text(harness_formula(harness))
for package, formula in (("plumage-tray", tray_formula), ("plumage-desktop", desktop_formula)):
    file = ROOT / f"Formula/{package}.rb"
    if any(name.startswith(f"{package}-") for name in sums):
        file.write_text(formula())
    else:
        file.unlink(missing_ok=True)
