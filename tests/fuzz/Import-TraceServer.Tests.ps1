BeforeAll {
    Import-Module "$PSScriptRoot/../../source/Trace.psd1" -Force
}

Describe 'Inventory port fuzzing' {
    It 'round-trips valid ports and rejects malformed ones (seed 20261227)' {
        $random = [Random]::new(20261227)
        $path = Join-Path $TestDrive 'fuzz.json'
        $invalid = @(' ', '-', '+', '.', 'a', '/', '0x', "`t", "`n", [string][char]0)
        foreach ($i in 1..64) {
            $port = $random.Next(1, 65536)
            $record = @{ Name = "vm$i"; Port = $port }
            $record | ConvertTo-Json -Compress | Set-Content -LiteralPath $path
            (Import-TraceServer $path).Port | Should -Be $port

            $digits = [string]$port
            $record.Port = $digits.Insert($random.Next($digits.Length + 1), $invalid[$random.Next($invalid.Count)])
            $json = $record | ConvertTo-Json -Compress
            Set-Content -LiteralPath $path -Value $json
            { Import-TraceServer $path } | Should -Throw '*invalid port*' -Because $json
        }
    }
}
