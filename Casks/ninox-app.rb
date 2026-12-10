cask "ninox-app" do
  version "1.1.1"
  sha256 "a3b46d13b068a0f75a3e666842b360bf53cbca6840b742140d9a04188e2a0b4c"

  url "https://github.com/Made-by-Moonlight/ninox/releases/download/v#{version}/Ninox.app.zip"
  name "Ninox"
  desc "Desktop interface for the Ninox coding-agent orchestrator"
  homepage "https://github.com/Made-by-Moonlight/ninox"

  app "Ninox.app"
end
