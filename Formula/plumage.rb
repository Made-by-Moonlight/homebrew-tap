class Plumage < Formula
  desc "Command-line client and agent runner for the Plumage swarm orchestrator"
  homepage "https://github.com/Made-by-Moonlight/plumage"
  if OS.mac?
    url "https://github.com/Made-by-Moonlight/plumage/releases/download/v0.7.12/plumage-0.7.12-aarch64-apple-darwin.tar.gz"
    sha256 "3328c628a603836ec04d2dda35b01b750e565ef88339aacb6ed6c8d4555bd064"
  else
    url "https://github.com/Made-by-Moonlight/plumage/releases/download/v0.103.10/plumage-0.103.10-x86_64-unknown-linux-gnu.tar.gz"
    sha256 "68e3c2a3b61401c8532501febc31000c875d5b6577ad3635e4c3d3da2b589402"
  end
  license "MIT"

  depends_on "git-lfs"

  on_macos do
    depends_on arch: :arm64
  end

  on_linux do
    depends_on arch: :x86_64
    depends_on "bubblewrap"
  end

  def install
    bin.install "plumage", "plumage-roost", "plumage-relay"
    (libexec/"services").mkpath
    (libexec/"services/#{service_name}.service").write <<~EOS if OS.linux?
      #{service.to_systemd_unit.chomp}
      EnvironmentFile=-%h/.homebrew/services/plumage.env
      EnvironmentFile=-%E/homebrew/services/plumage.env
    EOS
  end

  def caveats
    settings = "#{ENV.fetch("HOMEBREW_USER_CONFIG_HOME", "~/.homebrew")}/services"
    agent = "\n  printf 'SSH_AUTH_SOCK=%s\\n' \"$SSH_AUTH_SOCK\" >> #{settings}/plumage.env" if OS.linux?
    <<~EOS
      The roost runs this machine's plumes, and needs a Plumage server:
        brew install made-by-moonlight/tap/plumage-server

      Plumes need an agent harness. Install at least one, at any time; the roost
      finds it without a restart. Then log in to it, once on each machine:
        claude:
          brew install made-by-moonlight/tap/plumage-claude
          #{HOMEBREW_PREFIX}/opt/plumage-claude/libexec/login
        codex:
          brew install made-by-moonlight/tap/plumage-codex
          #{HOMEBREW_PREFIX}/opt/plumage-codex/libexec/login
        opencode:
          brew install opencode
          opencode auth login
        antigravity:
          brew install --cask antigravity-cli
          agy login
      Add --device-auth for codex, or --no-browser for antigravity,
      to log in where there is no browser.

      A service does not see your shell's PATH, only Homebrew's programs and the
      system's. If your build tools, or harnesses you installed in another way,
      are elsewhere, write your PATH down for the roost in a terminal where they
      work. Do this again, and restart the roost, when it changes:
        mkdir -p #{settings}
        printf 'PATH=%s\\n' "$PATH" > #{settings}/plumage.env#{agent}
        chmod 600 #{settings}/plumage.env
      If you set PLUMAGE_SERVER, PLUMAGE_HOME or XDG_DATA_HOME, add them too.
      The log, #{var}/log/plumage-roost.log, says which harnesses it found.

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
    assert_equal "plumage-relay #{version}", shell_output("#{bin}/plumage-relay --version").strip
    ENV["PLUMAGE_HOME"] = testpath/"home"
    assert_match "no roost is running", shell_output("#{bin}/plumage plumes 2>&1", 1)
    log = testpath/"roost.log"
    roost = spawn bin/"plumage-roost", "--server", "http://127.0.0.1:#{free_port}", [:out, :err] => log.to_s
    begin
      50.times do
        break if (testpath/"home/run/ask.sock").exist?

        sleep 0.2
      end
      assert_match "no plumes here yet", shell_output("#{bin}/plumage plumes")
    ensure
      Process.kill "TERM", roost
      Process.wait roost
    end
    assert_predicate $CHILD_STATUS, :success?
    assert_match "running 0 plumes", log.read
  end
end
