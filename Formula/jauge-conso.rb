class JaugeConso < Formula
  desc "Menu bar gauge for Claude plan usage"
  homepage "https://github.com/eazyfresh-org/homebrew-jauge"
  # Archive jointe à la release : GitHub compte ses téléchargements (onglet Releases).
  url "https://github.com/eazyfresh-org/homebrew-jauge/releases/download/v1.13.0/jauge-conso-1.13.0.tar.gz"
  sha256 "4c00a71eff3b28c81403ee1a0a31f4d41445d3ad5fe9fa0b5053c4591dfb79de"
  license "MIT"

  depends_on macos: :ventura

  def install
    # Les releases joignent l'app déjà compilée (universelle) : rien à compiler. Sans elle, on la compile.
    if File.exist?("prebuilt/Jauge Conso.app")
      prefix.install "prebuilt/Jauge Conso.app"
    else
      system "scripts/build.sh"
      prefix.install "build/Jauge Conso.app"
    end

    inreplace "jauge-conso.sh", "@APP@", "#{opt_prefix}/Jauge Conso.app"
    bin.install "jauge-conso.sh" => "jauge-conso"
  end

  def caveats
    <<~EOS
      Start the app, and run this again after each update:
        jauge-conso
      Before uninstalling:
        jauge-conso --uninstall
    EOS
  end

  test do
    system prefix/"Jauge Conso.app/Contents/MacOS/JaugeConso", "--selftest"
    assert_match version.to_s, shell_output("#{bin}/jauge-conso --version")
  end
end
