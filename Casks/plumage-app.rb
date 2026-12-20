cask "plumage-app" do
  version "0.7.4"
  sha256 "d50c9be7d5fb6ec56c3d0aedb2b41e252de648e380830472b2722d1a429c2ddb"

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
