class PlumageServer < Formula
  desc "Board server for the Plumage swarm orchestrator"
  homepage "https://github.com/Made-by-Moonlight/plumage"
  if OS.mac?
    url "https://github.com/Made-by-Moonlight/plumage/releases/download/v0.7.12/plumage-0.7.12-aarch64-apple-darwin.tar.gz"
    sha256 "3328c628a603836ec04d2dda35b01b750e565ef88339aacb6ed6c8d4555bd064"
  else
    url "https://github.com/Made-by-Moonlight/plumage/releases/download/v0.103.10/plumage-0.103.10-x86_64-unknown-linux-gnu.tar.gz"
    sha256 "68e3c2a3b61401c8532501febc31000c875d5b6577ad3635e4c3d3da2b589402"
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
