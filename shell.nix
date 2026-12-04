{ pkgs ? import <nixpkgs> { } }:

pkgs.mkShellNoCC {
  packages = with pkgs; [
    powershell                   
    powershell-editor-services   
    qemu                         
    openssh
    python3
  ];

  PSES_BUNDLE_PATH = "${pkgs.powershell-editor-services}/lib/powershell-editor-services";
  QEMU_EFI = "${pkgs.qemu}/share/qemu/edk2-aarch64-code.fd";

  shellHook = ''
    mkdir -p "$PWD/.modules"
    export PSModulePath="$PWD/.modules''${PSModulePath:+:$PSModulePath}"
    for m in powershell-yaml Pester; do
      [ -d "$PWD/.modules/$m" ] || pwsh -NoLogo -NoProfile -Command \
        "Save-PSResource -Name $m -Path '$PWD/.modules' -TrustRepository -Quiet" \
        || echo "shell.nix: could not fetch $m" >&2
    done
  '';
}
