class JaugeConso < Formula
  desc "Menu bar gauge for Claude plan usage"
  homepage "https://github.com/eazyfresh-org/homebrew-jauge"
  url "https://github.com/eazyfresh-org/homebrew-jauge.git", tag: "v1.1.0"
  license "MIT"

  depends_on macos: :ventura

  def install
    app = prefix/"Jauge Conso.app"
    (app/"Contents/MacOS").mkpath
    system "swiftc", "-O", "-swift-version", "5", "-parse-as-library",
           "-target", "#{Hardware::CPU.arch}-apple-macos13.0",
           "JaugeConso.swift", "-o", app/"Contents/MacOS/JaugeConso"
    cp "Info.plist", app/"Contents/Info.plist"
    # shortcut: le tag v1.1.0 n'a pas d'icône, retirer la condition après la 1.2.0.
    (app/"Contents/Resources").install "AppIcon.icns" if File.exist?("AppIcon.icns")
    system "codesign", "--force", "--sign", "-", app

    inreplace "jauge-conso.sh", "@APP@", "#{opt_prefix}/Jauge Conso.app"
    bin.install "jauge-conso.sh" => "jauge-conso"
  end

  def caveats
    <<~EOS
      Lance l'app (et relance cette commande après chaque mise à jour) :
        jauge-conso
      Avant de désinstaller :
        jauge-conso --desinstaller
    EOS
  end

  test do
    system prefix/"Jauge Conso.app/Contents/MacOS/JaugeConso", "--selftest"
    assert_match version.to_s, shell_output("#{bin}/jauge-conso --version")
  end
end
