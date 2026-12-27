class JaugeConso < Formula
  desc "Menu bar gauge for Claude plan usage"
  homepage "https://github.com/eazyfresh-org/homebrew-jauge"
  # Archive jointe à la release : GitHub compte ses téléchargements (onglet Releases).
  url "https://github.com/eazyfresh-org/homebrew-jauge/releases/download/v1.12.0/jauge-conso-1.12.0.tar.gz"
  sha256 "4077047809ab06a5d2ab7243a8ed6fceda6df4bc1ff06c7e9f8f2aa64f3b00f7"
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
