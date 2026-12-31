class PlumageTray < Formula
  desc "Shows this machine's Plumage plumes in the desktop's top bar"
  homepage "https://github.com/Made-by-Moonlight/plumage"
  url "https://github.com/Made-by-Moonlight/plumage/releases/download/v0.103.10/plumage-tray-0.103.10-x86_64-unknown-linux-gnu.tar.gz"
  sha256 "19d1e6088f7a0c60dca7ea59356032f7c397f44c93082c116083e1e2217a6a13"
  license "MIT"

  depends_on arch: :x86_64
  depends_on :linux

  def install
    libexec.install "plumage-tray"
    packages = { "server" => "plumage-server", "roost" => "plumage", "icon" => "plumage-tray" }
    services = packages.map do |program, package|
      unit = "#{service_name.sub(name, package)}.service"
      "#{program}=#{HOMEBREW_PREFIX}/opt/#{package}/libexec/services/#{unit}"
    end.join(":")
    (bin/"plumage-tray").write_env_script libexec/"plumage-tray", PLUMAGE_SERVICES: services
    (libexec/"services").mkpath
    (libexec/"services/#{service_name}.service").write <<~EOS
      #{service.to_systemd_unit.chomp}
      EnvironmentFile=-%h/.homebrew/services/plumage-tray.env
      EnvironmentFile=-%E/homebrew/services/plumage-tray.env
    EOS
    return unless File.directory?("share")

    inreplace "share/applications/com.madebymoonlight.plumage.start.desktop" do |s|
      s.gsub!(/^Exec=.*$/, "Exec=#{opt_bin}/plumage-tray --start")
      s.gsub!(/^Icon=.*$/, "Icon=#{opt_share}/icons/hicolor/256x256/apps/com.madebymoonlight.plumage.start.png")
    end
    share.install Dir["share/*"]
  end

  def start_entry = share/"applications/com.madebymoonlight.plumage.start.desktop"

  def caveats
    settings = "#{ENV.fetch("HOMEBREW_USER_CONFIG_HOME", "~/.homebrew")}/services"
    text = <<~EOS
      brew services start plumage-tray    shows Plumage now and at every login
      brew services stop plumage-tray     takes it away, also at the next login

      GNOME shows such icons only with its AppIndicator extension.

      If you set PLUMAGE_SERVER, PLUMAGE_HOME or XDG_DATA_HOME for the roost,
      add the same lines to #{settings}/plumage-tray.env
      The log is #{var}/log/plumage-tray.log
    EOS
    return text unless start_entry.exist?

    text + <<~EOS

      "Quit Plumage" in its menu stops the roost, this machine's board server and the
      icon. No work is lost, and what starts at login still does. "Start Plumage" in
      your launcher starts them again. Put it there, next to the app if you have that,
      with this command, once; upgrades keep it working:
        install -d ~/.local/share/applications && ln -sf #{HOMEBREW_PREFIX}/share/applications/com.madebymoonlight.plumage*.desktop ~/.local/share/applications/
      Delete the links when you uninstall this and the app:
        rm ~/.local/share/applications/com.madebymoonlight.plumage*.desktop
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
    if start_entry.exist?
      assert_path_exists start_entry.read[/^Exec=(\S+) --start$/, 1]
      assert_path_exists start_entry.read[/^Icon=(.*)$/, 1]
    end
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
