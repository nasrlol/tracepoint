function Read-TomlInventory {
    param($Path)
    # tomllib is included with Python 3.11+ in shell.nix.
    $reader = 'import sys,json,tomllib; print(json.dumps(tomllib.load(open(sys.argv[1],"rb"))["servers"]))'
    $json = & python3 -I -c $reader $Path
    if ($LASTEXITCODE) { throw 'Expected TOML [[servers]] records' }
    $json | ConvertFrom-Json
}
