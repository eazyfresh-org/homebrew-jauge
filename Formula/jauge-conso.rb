class JaugeConso < Formula
  desc "Menu bar gauge for Claude plan usage"
  homepage "https://github.com/eazyfresh-org/homebrew-jauge"
  # Archive jointe à la release : GitHub compte ses téléchargements (onglet Releases).
  url "https://github.com/eazyfresh-org/homebrew-jauge/releases/download/v1.10.1/jauge-conso-1.10.1.tar.gz"
  sha256 "b39ade0504478b998c14643c9d337c66790a6bfcbf910b19704cc2981276e2d1"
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
