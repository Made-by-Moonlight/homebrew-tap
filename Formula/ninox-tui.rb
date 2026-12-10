class NinoxTui < Formula
  desc "Terminal interface for the Ninox coding-agent orchestrator"
  homepage "https://github.com/Made-by-Moonlight/ninox"
  version "1.1.1"
  license "MIT"

  on_macos do
    depends_on arch: :arm64
    url "https://github.com/Made-by-Moonlight/ninox/releases/download/v#{version}/ninox-#{version}-aarch64-apple-darwin.tar.gz"
    sha256 "a3d97042a6bfa870bff4f6f8ca47f462d6659318f205d3a26d22413c3b8568fd"
  end

  on_linux do
    depends_on arch: :x86_64
    url "https://github.com/Made-by-Moonlight/ninox/releases/download/v#{version}/ninox-#{version}-x86_64-unknown-linux-gnu.tar.gz"
    sha256 "26fd616217db6cbf4623a1c0036eeb5f6f3b1172d6a6347f61feec125c795001"
  end

  head do
    url "https://github.com/Made-by-Moonlight/ninox.git", branch: "main"
    depends_on "cmake" => :build
    depends_on "pkgconf" => :build
    depends_on "rust" => :build
  end
  depends_on "tmux"


  def fetch
    return unless build.head?
    system "cargo", "build", "--release", "--locked", "-p", "ninox-tui", "--bin", "ninox-tui"
  end

  def install
    bin.install(build.head? ? "target/release/ninox-tui" : "ninox-tui")
    bin.install_symlink bin/"ninox-tui" => "nx"
  end


  test do
    assert_match "ninox", shell_output("#{bin}/ninox-tui --version")
  end
end
