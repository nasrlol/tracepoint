# Architectuur

## Overzicht

```
beheermachine                         server (niets extra geïnstalleerd)
─────────────                         ──────────────────────────────────
Trace-module                          sshd
  │  serverlijst (YAML)                 │  Subsystem powershell → pwsh -sshs
  │                                     ▼
  └─ SSH-remoting ──────────────────► pwsh-sessie van Trace
     (één sessie per server)            │  Get-PSHostProcessInfo / Get-Process
                                        │  NamedPipeConnectionInfo(pid)
                                        ▼
                                      pwsh-proces van het script
                                        └─ runspace 1 → Debugger
```

Alle logica zit in de module op de beheermachine. Op een server zijn alleen
`pwsh` (7.4 of hoger) en het `powershell`-subsystem van sshd nodig.

## Indeling van de module

- `source/Client/` verwerkt invoer en toont resultaten. De prompt gebruikt de publieke functies van de module.
- `source/Public/Server/` bevat de inventaris, verbindingen, controles en discovery. `source/Public/Monitoring/` bevat de loglezer.
- `source/Private/Inventory/` valideert inventarisregels en bouwt de resultaten van een servercontrole. De parsers blijven in `source/Private/Parsers/`.
- `source/Private/Transport/` voert opdrachten uit in bestaande sessies. Een opdracht sluit alleen de eigen PowerShell-instantie af. De client beheert de SSH-sessies.
- `source/Remote/Get-TraceHostInventory.ps1` levert dezelfde procesinformatie voor discovery en servercontroles. De functies in Remote kunnen zonder installatie van Trace op een server draaien.

`Find-TraceScript` en `Test-TraceServer` accepteren zowel een server als een reeks servers.
Standaard lopen er maximaal 32 opdrachten tegelijk met een gezamenlijke timeout van 10 seconden.
Discovery geeft resultaten door zodra een server antwoordt. De controle bewaart de volgorde van de inventaris.
De vroegere parallelle functienamen blijven beschikbaar als aliassen.

## Debugging van licht tot diep

| Niveau | Hoe | Grijpt in? |
|---|---|---|
| 0: logs | De parser zoekt in het script waar het naartoe logt (`Start-Transcript`, `Out-File`, `Add-Content`); die bestanden worden via SSH opgehaald | Nee |
| 1: crashrapport | Breakpoint op `$StackTrace`: legt bij een fout de callstack en variabelen vast | Alleen bij een fout |
| 2: tracepoints | Breakpoint met een actie zonder `break`: legt een waarde vast, het script loopt door | Licht |
| 3: attach | Aanhaken aan een al draaiend `pwsh`-proces en daar niveau 1 en 2 toepassen | Ja |

Niveau 1 tot 3 mogen alleen op servers met `trace_debug: true`.

## Attachen aan een draaiend script (niveau 3)

Aangetoond in `archived/poc/attach`. De keten:

1. **SSH-remoting** naar de server: `New-PSSession -HostName … -KeyFilePath …`.
2. **Het script vinden**: `pwsh`-processen waarvan de opdrachtregel naar het script wijst.
3. **Attachen**: `[NamedPipeConnectionInfo]::new($pid)` en `[runspacefactory]::CreateRunspace(...)`.
   Die runspace draait *in* het doelproces. Het is dezelfde weg die `Enter-PSHostProcess` gebruikt,
   maar dan zonder interactieve prompt. Op Linux is de pipe een Unix-socket in `/tmp`.
4. **De runspace van het script**: `Get-Runspace -Id 1`.
5. **Breakpoints met acties** rechtstreeks op `$runspace.Debugger`.

### Bevindingen uit de PoC

- `Set-PSBreakpoint -Runspace` weigert in een geattachte runspace:
  `Breakpoints cannot be set in the remote session because remote debugging is not supported by the current host.`
  De debugger-API rechtstreeks werkt wel: `SetVariableBreakpoint`, `SetLineBreakpoint`, `RemoveBreakpoint`.
- Acties moeten losse scriptblocks zijn (`[scriptblock]::Create(...)`), anders draaien ze in de
  verkeerde runspace. Hun resultaten gaan via een gedeelde wachtrij in het doelproces terug.
- Een actie zonder `break` stopt het script niet. Na het loskoppelen loopt het script gewoon door.
- Attachen vraagt dezelfde gebruiker als het script, of root: de socket is van die gebruiker.
- Bij het loskoppelen logt het doelproces een onschuldige `TransportError`.

### De AST van een functie in het doel opvragen

`Get-Command` via de pipe vindt de functies van het script niet: Trace zit in hetzelfde proces,
maar in een eigen runspace, en functies horen bij een runspace. Er zijn twee manieren om toch aan
de AST te komen.

**Keuze: `[Parser]::ParseFile`** op het bestand van het script. Dat is genoeg om van een
functienaam een regelnummer voor `SetLineBreakpoint` te maken.

**Alternatief: een breakpoint-actie als omweg.** Zet een breakpoint op een regel die vaak langskomt.
De actie draait in runspace 1, voert daar `Get-Command` uit en legt het resultaat in
`[AppDomain]`-data, die alle runspaces in het proces delen. Trace leest het daar uit en verwijdert
de breakpoint. Lokaal getest op een draaiend script, met een functie uit een geïmporteerd bestand.

```powershell
$action = [scriptblock]::Create(
    '[AppDomain]::CurrentDomain.SetData("fn", (Get-Command Get-Loaded).ScriptBlock.Ast)')
$breakpoint = $debugger.SetLineBreakpoint($path, $line, 0, $action)
# wachten op de treffer (met timeout), daarna RemoveBreakpoint en GetData("fn")
```

| | `ParseFile` | Breakpoint-actie |
|---|---|---|
| Voordelen | Eenvoudig; zonder attach te gebruiken en te testen; raakt het script niet aan | Geeft de versie die echt draait, ook als het bestand intussen gewijzigd is; je hoeft niet te weten in welk bestand de functie staat |
| Nadelen | Leest het bestand zoals het nu op schijf staat, dus regels kunnen verschoven zijn; je moet het bestand kennen; moet draaien op de machine waar het bestand staat | Omslachtig; werkt alleen als de regel geraakt wordt, dus een timeout is nodig; grijpt licht in op het script; de functie moet al geladen zijn |

Als echt stoppen werkt, kan `Debugger.ProcessCommand` de omweg waarschijnlijk vervangen: dat voert
een commando uit in de gestopte runspace. Dat is nog niet getest.

### Nog niet aangetoond

- Echt stoppen, rondkijken en hervatten (`DebuggerStop`-event, `Debug-Runspace`).
- Een crashrapport over SSH (lokaal werkt het, zie hieronder).

## Crashrapport (niveau 1)

PowerShell schrijft bij een fout naar de variabele `$StackTrace`, vóór het script wordt afgebroken.
Een breakpoint daarop vuurt dus terwijl de variabelen van het script nog bestaan.

1. `Watch-TraceCrash` haakt aan en zet `SetVariableBreakpoint('StackTrace', 'Write', $action, $null)`.
2. Trace koppelt los. Het script loopt door en de breakpoint blijft staan.
3. Bij een fout schrijft de actie (`source/Remote/Save-Crash.ps1`) regel, callstack en variabelen
   naar een JSON-bestand op de server. Een verbroken verbinding maakt dus niet uit.
4. `Get-TraceCrash` haalt het bestand op en toont de crash.

Lokaal getest (27 dec): `Invoke-Crash.ps1` gaf regel 12 en `$teller = 5`, ook nadat Trace was
losgekoppeld. Een crash in een functie gaf de variabelen per scope. Stap 4 bestaat nog niet.

- **Geen wrapper:** het script hoeft niet anders gestart te worden. `$ErrorActionPreference = 'Break'`
  valt af: de test bleef hangen, en een script dat zelf `'Stop'` zet, overschrijft de instelling.
- **Variabelen** lezen met `Get-Variable -Scope N`. `GetFrameVariables()` gaf in de actie niets terug.
- **Meerdere treffers per crash:** de breakpoint vuurt opnieuw in elke bovenliggende functie. De diepste telt.
- **Fouten die het script zelf opvangt** (`try/catch`) vuren ook. Bewaar elke treffer en bepaal
  achteraf welke het script beëindigde.
- **Maskeren:** `PSCredential` en `SecureString` nooit wegschrijven, ook niet genest in een object.
  Wachtwoorden als gewone tekst herkent dit niet.
- **Geen rapport** als het proces van buitenaf gestopt wordt (`kill -9`, geheugen op).

## Tests en CI

| Suite | Wat |
|---|---|
| `unit` | losse functies, zoals inventarissen lezen |
| `fuzz` | gegenereerde poorten, geldig en ongeldig |
| `mutation` | verandert regels in een kopie van de module; een unittest moet dan falen |
| `integration` | echte processen en named pipes, zonder SSH-server |

`./build.ps1 test` draait de eerste drie, net als CI. De testvloot (`tests/fleet/`) is voor handmatige tests over SSH.

`git push valencia HEAD` start CI: Valencia draait `.ci.sh` in een sandbox zonder netwerk. Resultaat via
`fal ci status`, `fal ci logs` of [het dashboard](https://ci.nsrddyn.com). De runner heeft het commando
`trace-ci` nodig: bouw `ci.nix` op een Nix-host met hetzelfde platform, en opnieuw als de vastgezette
dependencies veranderen. Lokaal: `nix-build ci.nix && ./result/bin/trace-ci`.

## Uitvoer

| Wat | Formaat | Waar |
|---|---|---|
| Crashrapport | JSON, één bestand per crash | Eerst op de server, daarna op de beheermachine, één map per server |
| Tracepoint-records | JSON Lines, één record per regel | Beheermachine, één bestand per sessie |

Het wegschrijven zit in één functie, zodat een ander formaat (bijvoorbeeld binair) één functie vervangt.
