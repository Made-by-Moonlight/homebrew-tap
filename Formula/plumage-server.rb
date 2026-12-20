class PlumageServer < Formula
  desc "Board server for the Plumage swarm orchestrator"
  homepage "https://github.com/Made-by-Moonlight/plumage"
  if OS.mac?
    url "https://github.com/Made-by-Moonlight/plumage/releases/download/v0.7.8/plumage-0.7.8-aarch64-apple-darwin.tar.gz"
    sha256 "f364858f12d5f7dab3df1d05e225f08dd80b4d32eae558eeea857c7cfe0f7641"
  else
    url "https://github.com/Made-by-Moonlight/plumage/releases/download/v0.7.8/plumage-0.7.8-x86_64-unknown-linux-gnu.tar.gz"
    sha256 "3d69e6e257c803cb7293564e3745b7b4892ec31e10e2193a055e6fed4ed16fb2"
  end
  license "MIT"

  depends_on "made-by-moonlight/tap/plumage" => :test

  on_macos do
    depends_on arch: :arm64
  end

  on_linux do
    depends_on arch: :x86_64
  end

  def install
    bin.install "plumage-server"
    (var/"plumage-server").mkpath
    (libexec/"services").mkpath
    (libexec/"services/#{service_name}.service").write <<~EOS if OS.linux?
      #{service.to_systemd_unit.chomp}
      EnvironmentFile=-%h/.homebrew/services/plumage-server.env
      EnvironmentFile=-%E/homebrew/services/plumage-server.env
    EOS
  end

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
        #{var}/plumage-server
    EOS
  end

  service do
    run [opt_bin/"plumage-server", "--listen", "127.0.0.1:7457",
         "--database", "sqlite://#{var}/plumage-server/plumage.db"]
    keep_alive true
    restart_delay 5
    working_dir var/"plumage-server"
    log_path var/"log/plumage-server.log"
    error_log_path var/"log/plumage-server.log"
  end

  test do
    address = "127.0.0.1:#{free_port}"
    ENV["PLUMAGE_SERVER"] = "http://#{address}"
    plumage = formula_opt_bin("made-by-moonlight/tap/plumage")/"plumage"
    command = [bin/"plumage-server", "--listen", address, "--database", "sqlite://#{testpath}/board.db"]
    2.times do |start|
      server = spawn(*command.map(&:to_s))
      begin
        50.times do
          break if quiet_system plumage, "board"

          sleep 0.2
        end
        system plumage, "add", "try-it", "--title", "Try it", "--outcome", "It was tried" if start.zero?
        assert_match "It was tried", shell_output("#{plumage} show try-it")
      ensure
        Process.kill "TERM", server
        Process.wait server
      end
    end
  end
end
