class PlumageClaude < Formula
  desc "Claude harness, in the version that Plumage was tested with"
  homepage "https://github.com/Made-by-Moonlight/plumage"
  url "https://github.com/Made-by-Moonlight/plumage/releases/download/v0.103.10/plumage-claude-0.118.1.tar.gz"
  sha256 "304c5a1fe9e1aacbd50a917fcb124005702a23fa5f1f94afad2ebf63e30448ec"
  license :cannot_represent

  depends_on "node@24"

  on_macos do
    depends_on arch: :arm64
  end

  on_linux do
    depends_on arch: :x86_64
  end

  preserve_rpath
  allow_network_access! :build

  def install
    system "npm", "ci", "--ignore-scripts", "--no-audit", "--no-fund", "--cache=#{buildpath}/.npm"
    libexec.install Dir["*"]
    libexec.install_symlink formula_opt_bin("node@24")/"node"
  end

  def caveats
    <<~EOS
      Only Plumage uses this. It does not touch a Claude you installed yourself,
      but it uses the same login. If there is none on this machine yet, log in:
        #{opt_libexec}/login
      It shows an address to open anywhere, and asks for the code you get there.

      A running roost finds it without a restart. Run `plumage pause` before you
      upgrade or uninstall it, and `plumage resume` afterwards.
    EOS
  end

  test do
    ENV["HOME"] = testpath
    ENV["PATH"] = "/usr/bin:/bin"
    hello = { jsonrpc: "2.0", id: 1, method: "initialize",
              params: { protocolVersion: 1, clientCapabilities: {} } }
    IO.popen([opt_libexec/"claude-agent-acp"], "r+") do |harness|
      harness.puts JSON.generate(hello)
      answer = JSON.parse(harness.gets)
      assert_equal 1, answer.dig("result", "protocolVersion")
      assert_equal version.to_s[/^[^-]+/], answer.dig("result", "agentInfo", "version")
      Process.kill "KILL", harness.pid
    end
    assert_match "Usage: claude", shell_output("#{opt_libexec}/login --help 2>&1")
    refute_path_exists HOMEBREW_PREFIX/"bin/claude-agent-acp"
  end
end
