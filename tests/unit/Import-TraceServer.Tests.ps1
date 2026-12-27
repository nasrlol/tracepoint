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
