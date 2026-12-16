class Plumage < Formula
  desc "Command-line client and agent runner for the Plumage swarm orchestrator"
  homepage "https://github.com/Made-by-Moonlight/plumage"
  if OS.mac?
    url "https://github.com/Made-by-Moonlight/plumage/releases/download/v0.1.0/plumage-0.1.0-aarch64-apple-darwin.tar.gz"
    sha256 "be69e77e6172088ebb583bb3d61b3d87c69b84cb17346aa685553444f0cc7f9a"
  else
    url "https://github.com/Made-by-Moonlight/plumage/releases/download/v0.1.0/plumage-0.1.0-x86_64-unknown-linux-gnu.tar.gz"
    sha256 "625e4baa2a9cef955abe7c341b31bafd30d1d4c80cbd1fe98a4b0d2812d3f36a"
  end
  license "MIT"

  on_macos do
    depends_on arch: :arm64
  end

  on_linux do
    depends_on arch: :x86_64
  end

  def install
    bin.install "plumage", "plumage-roost", "plumage-relay"
  end

  def caveats
    settings = "#{ENV.fetch("HOMEBREW_USER_CONFIG_HOME", "~/.homebrew")}/services"
    agent = "\n  printf 'SSH_AUTH_SOCK=%s\\n' \"$SSH_AUTH_SOCK\" >> #{settings}/plumage.env" if OS.linux?
    <<~EOS
      The roost runs this machine's plumes, and needs a Plumage server:
        brew install made-by-moonlight/tap/plumage-server

      A service does not see your shell's PATH. In a terminal where your
      harnesses and build tools work, write it down for the roost. Do this
      again, and restart the roost, when it changes:
        mkdir -p #{settings}
        printf 'PATH=%s\\n' "$PATH" > #{settings}/plumage.env#{agent}
        chmod 600 #{settings}/plumage.env
      If you set PLUMAGE_SERVER, PLUMAGE_HOME or XDG_DATA_HOME, add them too.
      The log, #{var}/log/plumage-roost.log, says which harnesses it found.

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
