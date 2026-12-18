using namespace System.Collections.Specialized;

function Read-AnsibleInventory
{
    param([Parameter(Mandatory)] [string]$Path)

    Import-Module powershell-yaml -ErrorAction Stop
    $yaml = Get-Content $Path -Raw | ConvertFrom-Yaml -Ordered
    if (-not $yaml.all) { throw "${Path}: geen 'all:' bovenaan" }

    $hosts = [ordered]@{}
    Read-AnsibleGroup -Group $yaml.all -Inherited @{} -Hosts $hosts

    foreach ($name in $hosts.Keys)
    {
        $v = $hosts[$name]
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
    param($Group, [hashtable]$Inherited, [OrderedDictionary]$Hosts)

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
            if ($own) { foreach ($k in $own.Keys) { $Hosts[$name][$k] = $own[$k] } }
        }
    }

    if ($Group.children)
    {
        foreach ($child in $Group.children.Keys)
        {
            Read-AnsibleGroup -Group $Group.children[$child] -Inherited $vars -Hosts $Hosts
        }
    }
}
