# The same Nixpkgs snapshot for the development shell and the offline runner.
import (builtins.fetchTarball {
  url = "https://github.com/NixOS/nixpkgs/archive/ab5c18fdedfc8f9bbc9d773f10a540790e2787a7.tar.gz";
  sha256 = "sha256-iKXCN36qYfBni+3nH4vAd98/kshoIsPB2S9mYWhma30=";
}) { }
