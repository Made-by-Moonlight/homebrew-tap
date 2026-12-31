class PlumageCodex < Formula
  desc "Codex harness, in the version that Plumage was tested with"
  homepage "https://github.com/Made-by-Moonlight/plumage"
  url "https://github.com/Made-by-Moonlight/plumage/releases/download/v0.103.10/plumage-codex-2.16.1.tar.gz"
  sha256 "cf0a66c0a48f5ba31c7c89fce419329a72de7de4d86f9a1ed6534799b91da7a1"
  license "Apache-2.0"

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
      Only Plumage uses this. It does not touch a Codex you installed yourself,
      but it uses the same login. If there is none on this machine yet, log in:
        #{opt_libexec}/login
      Without a browser on this machine, add --device-auth to that command.

      A running roost finds it without a restart. Run `plumage pause` before you
      upgrade or uninstall it, and `plumage resume` afterwards.
    EOS
  end

  test do
    ENV["HOME"] = testpath
    ENV["PATH"] = "/usr/bin:/bin"
    hello = { jsonrpc: "2.0", id: 1, method: "initialize",
              params: { protocolVersion: 1, clientCapabilities: {} } }
    IO.popen([opt_libexec/"codex-acp"], "r+") do |harness|
      harness.puts JSON.generate(hello)
      answer = JSON.parse(harness.gets)
      assert_equal 1, answer.dig("result", "protocolVersion")
      assert_equal version.to_s[/^[^-]+/], answer.dig("result", "agentInfo", "version")
      Process.kill "KILL", harness.pid
    end
    assert_match "Usage: codex", shell_output("#{opt_libexec}/login --help 2>&1")
    refute_path_exists HOMEBREW_PREFIX/"bin/codex-acp"
  end
end
