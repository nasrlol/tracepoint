BeforeAll {
    Import-Module "$PSScriptRoot/../../source/Trace.psd1" -Force
}

Describe 'Import-TraceServer' {
    It 'accepts port <Port>' -ForEach @(@{Port=1}, @{Port=65535}) {
        Set-Content "$TestDrive/port.json" ('{"Name":"vm","Port":' + $Port + '}')
        (Import-TraceServer "$TestDrive/port.json").Port | Should -Be $Port
    }

    It 'reads <File> as a TraceServer' -ForEach @(
        @{File='lab.yml'; Data='all: {vars: {ansible_port: 2222}, children: {lab: {hosts: {vm01: {ansible_host: localhost}}}}}'}
        @{File='lab.ini'; Data="[lab:children]`nweb`n[lab:vars]`nansible_port=2222`n[web]`nvm01 ansible_host=localhost"}
        @{File='config'; Data="Host vm01`n HostName localhost`n Port 2222`nHost *`n Port 22"}
        @{File='lab.json'; Data='[{"Name":"vm01","HostName":"localhost","Port":2222}]'}
        @{File='lab.csv'; Data="Name,HostName,Port`nvm01,localhost,2222"}
        @{File='lab.psd1'; Data="@{Servers=@(@{Name='vm01';HostName='localhost';Port=2222})}"}
        @{File='lab.tf'; Data='server "vm01" { HostName = "localhost"
            Port = 2222 }'}
        @{File='lab.toml'; Data='[[servers]]
            Name = "vm01"
            HostName = "localhost"
            Port = 2222'}
        @{File='lab.xml'; Data='<servers><server Name="vm01" HostName="localhost" Port="2222"/></servers>'}
        @{File='.env'; Data="NAME=vm01`nHOSTNAME=localhost`nPORT=2222"}
    ) {
        $path = Join-Path $TestDrive $File
        Set-Content $path $Data
        $server = Import-TraceServer $path
        $server.GetType().Name | Should -Be TraceServer
        $server.Name | Should -Be vm01
        $server.HostName | Should -Be localhost
        $server.Port | Should -Be 2222
        $server.Debug | Should -BeFalse
    }

    It 'reads text and applies defaults' {
        Set-Content "$TestDrive/lab.txt" "# lab`nvm01`nvm02"
        $servers = Import-TraceServer "$TestDrive/lab.txt"
        $servers.Name | Should -Be @('vm01','vm02')
        $servers[0].Port | Should -Be 22
    }

    It 'resolves keys and parses explicit booleans with a format override' {
        Set-Content "$TestDrive/custom" "Name,Debug,KeyFilePath`nvm01,false,./key`nvm02,true,./key"
        $servers = Import-TraceServer "$TestDrive/custom" -Format CSV
        $servers[0].KeyFilePath | Should -Be (Join-Path $TestDrive key)
        $servers[0].Debug | Should -BeFalse
        $servers[1].Debug | Should -BeTrue
    }

    It 'rejects <Data>' -ForEach @(
        @{Data='{"Name":"vm","Port":65536}'}
        @{Data='{"Name":"vm","Debug":"maybe"}'}
        @{Data='[{"Name":"vm"},{"Name":"vm"}]'}
        @{Data='{"Port":22}'}
    ) {
        Set-Content "$TestDrive/bad.json" $Data
        { Import-TraceServer "$TestDrive/bad.json" } | Should -Throw
    }
}

Describe 'Inventory edge cases' {
    BeforeAll {
        Import-Module "$PSScriptRoot/../../source/Trace.psd1"
    }

    It 'keeps host overrides across multiple INI groups' {
        Set-Content "$TestDrive/groups.ini" @'
[all:vars]
ansible_port=22
[web]
vm01 ansible_user=dbg ansible_port=2222 trace_debug=true
[lab]
vm01
'@
        $server = Import-TraceServer "$TestDrive/groups.ini"
        $server.Port | Should -Be 2222
        $server.UserName | Should -Be dbg
        $server.Debug | Should -BeTrue
    }

    It 'rejects recursive child groups' {
        Set-Content "$TestDrive/cycle.ini" "[all:children]`nlab`n[lab:children]`nlab"
        { Import-TraceServer "$TestDrive/cycle.ini" } | Should -Throw '*Circular*'
    }

    It 'reads numbered environment records' {
        Set-Content "$TestDrive/lab.env" "SERVER_1_NAME=a`nSERVER_2_NAME=b`nSERVER_2_USERName=dbg"
        $servers = Import-TraceServer "$TestDrive/lab.env"
        $servers.Name | Should -Be @('a','b')
        $servers[1].UserName | Should -Be dbg
    }

    It 'rejects unsupported expressions' {
        Set-Content "$TestDrive/lab.hcl" 'server "vm" { Port = var.port }'
        { Import-TraceServer "$TestDrive/lab.hcl" } | Should -Throw
    }

    It 'uses the SSH wildcard default only for matching hosts' {
        Set-Content "$TestDrive/ssh_config" "Host vm01 vm02`n User dbg`nHost vm* !vm02`n Port 2222"
        $servers = Import-TraceServer "$TestDrive/ssh_config"
        $servers.Port | Should -Be @(2222,22)
    }
}

Describe 'Inventory validation and defaults' {
    It 'reads all hosts in a <Shape> in order' -ForEach @(
        @{ Shape='JSON array'; Data='[{"Name":"a"},{"Name":"b"}]' }
        @{ Shape='JSON object'; Data='{"servers":[{"Name":"a"},{"Name":"b"}]}' }
    ) {
        Set-Content "$TestDrive/hosts.json" $Data
        (Import-TraceServer "$TestDrive/hosts.json").Name | Should -Be @('a', 'b')
    }

    It 'emits no partial results when a later server is invalid' {
        Set-Content "$TestDrive/hosts.json" '[{"Name":"ok"},{"Name":"bad","Port":0}]'
        $seen = [System.Collections.Generic.List[string]]::new()
        { Import-TraceServer "$TestDrive/hosts.json" | ForEach-Object { $seen.Add($_.Name) } } |
            Should -Throw '*invalid port for bad*'
        $seen.Count | Should -Be 0
    }

    It 'keeps inherited YAML settings isolated across sibling groups' {
        Set-Content "$TestDrive/lab.yaml" @'
all:
  vars: { ansible_user: reader, ansible_port: 22 }
  children:
    web:
      vars: { ansible_port: 2222, trace_debug: true }
      hosts:
        first: { ansible_user: writer }
    other:
      hosts:
        second: {}
'@
        $first, $second = Import-TraceServer "$TestDrive/lab.yaml"
        $first.UserName | Should -Be writer
        $first.Port | Should -Be 2222
        $first.Debug | Should -BeTrue
        $second.UserName | Should -Be reader
        $second.Port | Should -Be 22
        $second.Debug | Should -BeFalse
    }

    It 'preserves a comment character inside a quoted TOML key path' {
        Set-Content "$TestDrive/lab.toml" @'
[[servers]]
Name = 'first'
KeyFilePath = 'keys/my#key' # relative to the inventory
Debug = false
[[servers]]
Name = "second"
Debug = true
'@
        $first, $second = Import-TraceServer "$TestDrive/lab.toml"
        $first.KeyFilePath | Should -Be (Join-Path $TestDrive 'keys/my#key')
        $first.Debug | Should -BeFalse
        $second.Debug | Should -BeTrue
    }

    It 'rejects <Case> with an actionable diagnostic' -ForEach @(
        @{ Case='unknown extension'; File='hosts.unknown'; Data='vm'; Match='*Specify -Format*' }
        @{ Case='empty list'; File='hosts.txt'; Data='# empty'; Match='*empty inventory*' }
        @{ Case='missing root'; File='hosts.yml'; Data='hosts: {}'; Match='*top-level all*' }
        @{ Case='SSH includes'; File='config'; Data='Include other.conf'; Match='*Unsupported SSH directive Include*' }
        @{ Case='non-server HCL'; File='hosts.hcl'; Data='resource "vm" {}'; Match='*static HCL server block*' }
        @{ Case='incomplete HCL'; File='hosts.tf'; Data='server "a" {'; Match='*static HCL server block*' }
        @{ Case='multiple assignments'; File='hosts.tf'; Data='server "a" { UserName = "reader" Port = 22 }'; Match='*one literal HCL assignment*' }
        @{ Case='missing TOML header'; File='hosts.toml'; Data="Name='a'"; Match='*header*' }
        @{ Case='unterminated TOML'; File='hosts.toml'; Data="[[servers]]`nName='a"; Match='*Unterminated string*' }
        @{ Case='duplicate TOML keys'; File='hosts.toml'; Data="[[servers]]`nName='a'`nName='b'"; Match='*Duplicate TOML key Name*' }
    ) {
        $path = Join-Path $TestDrive $File
        Set-Content $path $Data
        { Import-TraceServer $path } | Should -Throw $Match
    }
}
