class Bspark < Formula
  desc "Apache Spark Connect client and SQL command-line tool written in Blood"
  homepage "https://blood-spark.dev/"
  version "0.3.0"
  license "MIT"

  on_macos do
    depends_on arch: :arm64
    depends_on macos: :sequoia

    on_arm do
      url "https://github.com/com-vitthalmirji/blood-spark/releases/download/v#{version}/bspark-macos-arm64.tar.gz"
      sha256 "5f8852c57467f0055ecd052d97db6ce3f5f12018326febb30bab67f5567ea74c"
    end
    # Intel Macs are refused by depends_on above; this URL only lets brew load the formula there.
    on_intel do
      url "https://github.com/com-vitthalmirji/blood-spark/releases/download/v#{version}/bspark-macos-arm64.tar.gz"
      sha256 "5f8852c57467f0055ecd052d97db6ce3f5f12018326febb30bab67f5567ea74c"
    end
  end

  on_linux do
    depends_on arch: :x86_64

    on_intel do
      url "https://github.com/com-vitthalmirji/blood-spark/releases/download/v#{version}/bspark-linux-x86_64.tar.gz"
      sha256 "86066f8e39566b83d2772b7cb94cb30ee563f850b4b84c8547c5b27c4c754588"
    end
    # ARM Linux is refused by depends_on above; this URL only lets brew load the formula there.
    on_arm do
      url "https://github.com/com-vitthalmirji/blood-spark/releases/download/v#{version}/bspark-linux-x86_64.tar.gz"
      sha256 "86066f8e39566b83d2772b7cb94cb30ee563f850b4b84c8547c5b27c4c754588"
    end
  end

  def install
    bin.install "bspark"
    doc.install "LICENSE", *Dir["BLOOD-*"]
  end

  def caveats
    <<~EOS
      bspark connects to a Spark Connect server; it does not start one.
      See https://blood-spark.dev/guide/getting-started for a local server.
    EOS
  end

  test do
    assert_match "A command-line Spark Connect client", shell_output("#{bin}/bspark --help")
  end
end
