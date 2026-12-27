{ pkgs }:

let
  gallery = name: version: hash: pkgs.fetchurl {
    url = "https://cdn.powershellgallery.com/packages/${name}.${version}.nupkg";
    inherit hash;
  };

  pester = gallery "pester" "6.3.0" "sha256-y2CXKs6UfG9Mo3tNMv75G0m/wxe8Omb933TUGT/Co6I=";
  yaml = gallery "powershell-yaml" "0.4.12" "sha256-1GArx6Sgk3ZlIEItU8qLCazeFiKG+uEeLubI7f6geBA=";
in
pkgs.runCommand "trace-powershell-modules" { nativeBuildInputs = [ pkgs.unzip ]; } ''
  mkdir -p "$out"
  unzip -q ${pester} -d "$out/Pester"
  unzip -q ${yaml} -d "$out/powershell-yaml"
  test -f "$out/Pester/Pester.psd1"
  test -f "$out/powershell-yaml/powershell-yaml.psd1"
''
