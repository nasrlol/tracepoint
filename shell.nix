{ pkgs ? import ./nix/pkgs.nix }:

let
  modules = import ./nix/modules.nix { inherit pkgs; };
  editorServices = "${pkgs.powershell-editor-services}/lib/powershell-editor-services";
in
pkgs.mkShellNoCC {
  packages = with pkgs; [
    powershell
    (import ./ci.nix { inherit pkgs; })
    powershell-editor-services
    qemu
    openssh
    python3
  ];

  PSES_BUNDLE_PATH = editorServices;
  QEMU_EFI = "${pkgs.qemu}/share/qemu/edk2-aarch64-code.fd";

  shellHook = ''
    export PSModulePath="${modules}:${editorServices}''${PSModulePath:+:$PSModulePath}"

    # Plain `nix-shell` starts bash: continue in the user's login shell instead.
    # direnv and `nix-shell --run` are not interactive and skip this.
    if [[ $- == *i* && -t 0 ]]; then
      if command -v getent >/dev/null; then
        login_shell=$(getent passwd "$(id -un)" | cut -d: -f7)
      else
        login_shell=$(dscl . -read "/Users/$(id -un)" UserShell 2>/dev/null | cut -d' ' -f2)
      fi
      if [[ -x $login_shell && ''${login_shell##*/} != bash ]]; then
        export SHELL=$login_shell
        unset login_shell
        exec "$SHELL"
      fi
      unset login_shell
    fi
  '';
}
