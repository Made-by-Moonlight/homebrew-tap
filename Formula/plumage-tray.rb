class PlumageTray < Formula
  desc "Shows this machine's Plumage plumes in the desktop's top bar"
  homepage "https://github.com/Made-by-Moonlight/plumage"
  url "https://github.com/Made-by-Moonlight/plumage/releases/download/v0.3.0/plumage-tray-0.3.0-x86_64-unknown-linux-gnu.tar.gz"
  sha256 "f4e23263a251e59684d745d367edb37ecbeac5d27017a50ad7c7e5fab15cb454"
  license "MIT"

  depends_on arch: :x86_64
  depends_on :linux

  def install
    bin.install "plumage-tray"
  end

  def caveats
    settings = "#{ENV.fetch("HOMEBREW_USER_CONFIG_HOME", "~/.homebrew")}/services"
    <<~EOS
      brew services start plumage-tray    shows Plumage now and at every login
      brew services stop plumage-tray     takes it away, also at the next login

      "Quit this icon" in its menu takes it away until the next login. It changes
      nothing else: the plumes, the roost and the server stay as they are.

      GNOME shows such icons only with its AppIndicator extension.

      If you set PLUMAGE_SERVER, PLUMAGE_HOME or XDG_DATA_HOME for the roost,
      add the same lines to #{settings}/plumage-tray.env
      The log is #{var}/log/plumage-tray.log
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
    assert_equal "plumage-tray #{version}", shell_output("#{bin}/plumage-tray --version").strip
    ENV["PLUMAGE_HOME"] = testpath/"home"
    ENV["PLUMAGE_SERVER"] = "http://127.0.0.1:#{free_port}"
    ENV["DBUS_SESSION_BUS_ADDRESS"] = "unix:path=#{testpath}/no-bus"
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
