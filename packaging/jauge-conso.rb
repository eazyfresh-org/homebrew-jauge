class JaugeConso < Formula
  desc "Menu bar gauge for Claude plan usage"
  homepage "https://github.com/eazyfresh-org/homebrew-jauge"
  # Archive jointe à la release : GitHub compte ses téléchargements (onglet Releases).
  url "https://github.com/eazyfresh-org/homebrew-jauge/releases/download/v@VERSION@/jauge-conso-@VERSION@.tar.gz"
  sha256 "@SHA256@"
  license "MIT"

  depends_on macos: :ventura

  def install
    system "scripts/build.sh"
    prefix.install "build/Jauge Conso.app"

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
