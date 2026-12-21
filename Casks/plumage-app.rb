cask "plumage-app" do
  version "0.7.11"
  sha256 "8ff5bfd64663bf137123100e241eb1b8b4d1b26f5d0a0798bd0e94a354f4bccb"

  url "https://github.com/Made-by-Moonlight/plumage/releases/download/v#{version}/Plumage.app.zip"
  name "Plumage"
  desc "Desktop board for the Plumage swarm orchestrator"
  homepage "https://github.com/Made-by-Moonlight/plumage"

  depends_on arch: :arm64
  depends_on macos: :monterey

  app "Plumage.app"

  zap trash: "~/Library/Containers/com.madebymoonlight.plumage"

  caveats <<~EOS
    Plumage shows the board of a server on this Mac, at 127.0.0.1:7457:
      brew install made-by-moonlight/tap/plumage-server
      brew services start plumage-server

    It is signed, but not by an Apple developer account, so macOS blocks the
    first start. Allow it in System Settings > Privacy & Security.
  EOS
end
