function Start-ClientFixtures($state, $name)
{
    if (!$name) { $name = '*' }
    & "$PSScriptRoot/../../tests/Start-Fixtures.ps1" -Name $name
    $state.StartedFixtures = $true
}

function Stop-ClientFixtures($state)
{
    Invoke-ClientDetach $state
    & "$PSScriptRoot/../../tests/Stop-Fixtures.ps1"
    $state.StartedFixtures = $false
}
