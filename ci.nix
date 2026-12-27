# Build once outside the offline sandbox. Run trace-ci from the checked-out revision.
{ pkgs ? import ./nix/pkgs.nix }:

let
  modules = import ./nix/modules.nix { inherit pkgs; };
in
pkgs.writeShellScriptBin "trace-ci" ''
  export PSModulePath=${modules}
  exec ${pkgs.powershell}/bin/pwsh -NoLogo -NoProfile -NonInteractive -File ./build.ps1 test
''
