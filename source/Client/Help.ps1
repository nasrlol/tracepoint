function Show-TraceHelp([string]$Topic)
{
    $commands = [ordered]@{
        start   = '[script]',                'Start one local test script or all fixtures.',  'start Watch-DiskSpace'
        list    = '',                        'List local scripts and their process IDs.',     'list'
        logs    = '[server:]<pid|name> [tail]', 'Read logs (20 lines per file, here or this).',  'logs Watch-DiskSpace 5'
        stop    = '',                        'Detach and stop the test fixtures.',            'stop'
        clear   = '',                        'Clear the screen.',                             'clear'
        servers = '[path]',                  'Preview an inventory without connecting.',      'servers ./hosts.txt'
        connect = '<path>',                  'Connect to servers in an inventory.',           'connect ./tests/fleet/server.yml'
        test    = '[server]',                'Check one server or the whole inventory.',     'test vm02'
        scan    = '',                        'List scripts on connected servers.',            'scan'
        attach  = '[server:]<pid|name>',     'Attach to a local or remote script.',           'attach Invoke-Mule'
        watch   = 'crash [targets]',         'Watch current script or a list of targets.', 'watch crash vm01:944,vm02:994'
        unwatch = 'crash [targets]',         'Remove the selected crash watchers.',          'unwatch crash vm01:944'
        crashes = '[server] [pid]',          'Show saved error snapshots, newest first.',    'crashes vm01 944'
        bt      = '[pid]',                   'Show the call stack. Alias: backtrace.',        'bt'
        detach  = '',                        'Detach and leave the script running.',          'detach'
        help    = '[command]',               'List commands or show a usage example.',        'help logs'
        quit    = '',                        'Quit and clean up fixtures. Alias: exit.',      'quit'
    }

    if ($Topic -eq 'backtrace') { $Topic = 'bt' }
    if ($Topic -eq 'exit') { $Topic = 'quit' }
    if ($Topic -eq 'q') { $Topic = 'quit' }
    if ($Topic -and -not $commands.Contains($Topic)) {
        throw "Unknown command '$Topic'. Type help."
    }
    foreach ($name in $commands.Keys) {
        if ($Topic -and $Topic -ne $name) { continue }
        $syntax, $summary, $example = $commands[$name]
        $command = "$name $syntax".PadRight(34)
        $Host.UI.WriteLine("$command$summary")
        if ($Topic) { $Host.UI.WriteLine(("Example: $example").PadRight(79)) }
    }
}
