# Server inventories

Run `Import-TraceServer ./servers.csv` or specify `-Format SSHConfig` for a file with a custom name. File extensions select the format by default. Import reads local data only. It never opens a session or evaluates shell commands.

Each record needs a unique Name or HostName. Either defaults to the other. Port defaults to 22 (1–65535), Debug to false. UserName and KeyFilePath are optional. Relative key paths use the inventory directory and ~/ uses the home directory. SSH config uses the home directory for relative identities. Only supply trusted inventories when connecting.

| Format | Example inventory |
| --- | --- |
| YAML (.yaml, .yml) | `all: {hosts: {vm01: {ansible_host: localhost, ansible_port: 2222}}}` |
| INI (.ini) | `[lab]` followed by `vm01 ansible_host=localhost ansible_port=2222` |
| SSHConfig (config, ssh_config, .sshconfig) | `Host vm01` followed by separate HostName, User, Port and IdentityFile lines |
| JSON | `[{"Name":"vm01","HostName":"localhost","Port":2222}]` |
| CSV | `Name,HostName,Port` followed by `vm01,localhost,2222` |
| PSD1 | `@{ Servers = @(@{ Name = 'vm01'; Port = 2222 }) }` |
| HCL (.tf, .hcl) | `server "vm01" { Port = 2222 }` |
| TOML | `[[servers]]` followed by `Name = "vm01"` and `Port = 2222` on separate lines |
| XML | `<servers><server Name="vm01" Port="2222" /></servers>` |
| Text (.txt) | One hostname or IP address per line. Blank lines and # comments are ignored. |
| Env (.env) | `NAME=vm01` and `PORT=2222` on separate lines. For multiple records use SERVER_1_NAME, SERVER_1_PORT, SERVER_2_NAME, etc. |

YAML requires powershell-yaml. TOML supports [[servers]] records with single-line quoted strings, integers, booleans and comments. YAML and INI read Ansible hosts, nested children and group vars. Host variables override group defaults. Use ansible_host, ansible_port, ansible_user, ansible_ssh_private_key_file and trace_debug. INI supports literal hosts and key=value variables.

SSH config lists literal aliases and applies matching Host patterns in order, taking the first value per field. Include and Match are unsupported. HCL accepts only static server blocks with quoted strings, integers and booleans. Terraform resource evaluation, shell expansion and dynamic inventory scripts are outside this importer.
