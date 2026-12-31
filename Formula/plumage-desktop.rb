class PlumageDesktop < Formula
  desc "Desktop board for the Plumage swarm orchestrator, for Linux"
  homepage "https://github.com/Made-by-Moonlight/plumage"
  url "https://github.com/Made-by-Moonlight/plumage/releases/download/v0.103.10/plumage-desktop-0.103.10-x86_64-unknown-linux-gnu.tar.gz"
  sha256 "924b8ade3b0fad3949e48a30e39e80073b8478ca09207e545d87b01a81dae283"
  license "MIT"

  depends_on arch: :x86_64
  depends_on :linux

  def install
    libexec.install "plumage-desktop", "data", "lib"
    packages = { "server" => "plumage-server", "roost" => "plumage", "icon" => "plumage-tray" }
    services = packages.map do |program, package|
      unit = "#{service_name.sub(name, package)}.service"
      "#{program}=#{HOMEBREW_PREFIX}/opt/#{package}/libexec/services/#{unit}"
    end.join(":")
    (bin/"plumage-desktop").write_env_script libexec/"plumage-desktop", PLUMAGE_SERVICES: services
    inreplace "share/applications/com.madebymoonlight.plumage.desktop" do |s|
      s.gsub!(/^Exec=.*$/, "Exec=#{opt_bin}/plumage-desktop")
      s.gsub!(/^Icon=.*$/, "Icon=#{opt_share}/icons/hicolor/256x256/apps/com.madebymoonlight.plumage.png")
    end
    share.install Dir["share/*"]
  end

  def caveats
    <<~EOS
      Most desktops do not search Homebrew for applications. Put Plumage in your
      launcher with this command, once; upgrades keep it working:
        install -d ~/.local/share/applications && ln -sf #{HOMEBREW_PREFIX}/share/applications/com.madebymoonlight.plumage*.desktop ~/.local/share/applications/
      Delete the links when you uninstall this and plumage-tray:
        rm ~/.local/share/applications/com.madebymoonlight.plumage*.desktop

      It uses your system's own libraries: GTK 3, EGL and glibc 2.35 or newer. If it
      does not open, install them with your system's package manager: libgtk-3-0,
      libegl1 and libgles2 on Debian and Ubuntu, gtk3 and libglvnd elsewhere.

      It shows the board of a server on this machine, at 127.0.0.1:7457, and says
      so if it cannot reach one:
        brew install made-by-moonlight/tap/plumage-server
        brew services start plumage-server
    EOS
  end

  test do
    assert_path_exists libexec/"data/icudtl.dat"
    entry = (share/"applications/com.madebymoonlight.plumage.desktop").read
    assert_path_exists entry[/^Exec=(.*)$/, 1]
    assert_path_exists entry[/^Icon=(.*)$/, 1]
    refute_match "not found", shell_output("ldd #{libexec}/plumage-desktop")
  end
end
