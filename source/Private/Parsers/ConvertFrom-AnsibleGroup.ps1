function ConvertFrom-AnsibleGroup
{
    param($Group)

    $hosts = [ordered]@{}
    Read-AnsibleGroup $Group @{} $hosts @()

    foreach ($name in $hosts.Keys)
    {
        # A host can belong to several groups. Apply its own settings last.
        $settings = $hosts[$name].Defaults
        $overrides = $hosts[$name].Overrides
        foreach ($key in $overrides.Keys)
        {
            $settings[$key] = $overrides[$key]
        }

        @{
            Name        = $name
            HostName    = $settings.ansible_host
            Port        = $settings.ansible_port
            UserName    = $settings.ansible_user
            KeyFilePath = $settings.ansible_ssh_private_key_file
            Debug       = $settings.trace_debug
        }
    }
}

function Read-AnsibleGroup
{
    param($Group, $Inherited, $Hosts, $Parents)

    if ($Parents -contains $Group)
    {
        throw 'Circular inventory group'
    }

    # Each child gets a copy so it cannot change its siblings' defaults.
    $defaults = $Inherited.Clone()
    foreach ($key in $Group.vars.Keys)
    {
        $defaults[$key] = $Group.vars[$key]
    }

    foreach ($name in $Group.hosts.Keys)
    {
        if (-not $Hosts.Contains($name))
        {
            $Hosts[$name] = @{ Defaults = @{}; Overrides = @{} }
        }

        $server = $Hosts[$name]
        foreach ($key in $defaults.Keys)
        {
            $server.Defaults[$key] = $defaults[$key]
        }

        $settings = $Group.hosts[$name]
        foreach ($key in $settings.Keys)
        {
            $server.Overrides[$key] = $settings[$key]
        }
    }

    $parentsForChild = $Parents + @($Group)
    foreach ($child in $Group.children.Values)
    {
        Read-AnsibleGroup $child $defaults $Hosts $parentsForChild
    }
}
