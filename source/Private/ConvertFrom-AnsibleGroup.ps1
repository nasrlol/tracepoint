using namespace System.Collections.Specialized

function ConvertFrom-AnsibleGroup {
    param($Group)
    $hosts = [ordered]@{}
    $overrides = @{}
    Read-AnsibleGroup -Group $Group -Inherited @{} -Hosts $hosts -Overrides $overrides

    foreach ($name in $hosts.Keys)
    {
        $v = $hosts[$name]
        foreach ($key in $overrides[$name].Keys) { $v[$key] = $overrides[$name][$key] }
        @{
            Name        = $name
            HostName    = $v.ansible_host
            Port        = $v.ansible_port
            UserName    = $v.ansible_user
            KeyFilePath = $v.ansible_ssh_private_key_file
            Debug       = $v.trace_debug
        }
    }
}

function Read-AnsibleGroup
{
    param($Group, [hashtable]$Inherited, [OrderedDictionary]$Hosts, $Overrides, $Parents = @())

    if ($Parents -contains $Group) { throw 'Circular inventory group' }

    # own vars over the inherited ones (Clone: don't change the parent's table)
    $vars = $Inherited.Clone()
    if ($Group.vars) { foreach ($k in $Group.vars.Keys) { $vars[$k] = $Group.vars[$k] } }

    if ($Group.hosts)
    {
        foreach ($name in $Group.hosts.Keys)
        {
            if (-not $Hosts.Contains($name)) { $Hosts[$name] = @{} }   # host in two groups: merge
            foreach ($k in $vars.Keys) { $Hosts[$name][$k] = $vars[$k] }
            $own = $Group.hosts[$name]                                 # $null for "vm03:"
            if (-not $Overrides[$name]) { $Overrides[$name] = @{} }
            if ($own) { foreach ($k in $own.Keys) { $Overrides[$name][$k] = $own[$k] } }
        }
    }

    if ($Group.children)
    {
        foreach ($child in $Group.children.Keys)
        {
            Read-AnsibleGroup -Group $Group.children[$child] -Inherited $vars -Hosts $Hosts `
                -Overrides $Overrides -Parents ($Parents + @($Group))
        }
    }
}
