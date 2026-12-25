class JaugeConso < Formula
  desc "Menu bar gauge for Claude plan usage"
  homepage "https://github.com/eazyfresh-org/homebrew-jauge"
  # Archive jointe à la release : GitHub compte ses téléchargements (onglet Releases).
  url "https://github.com/eazyfresh-org/homebrew-jauge/releases/download/v1.11.0/jauge-conso-1.11.0.tar.gz"
  sha256 "c8ea9fa0ae981fe5de1f6f9e451db40c0637b0a1e40c89f77d4bf3b6debe2daf"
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
