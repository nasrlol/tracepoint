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

## Debugging van licht tot diep

| Niveau | Hoe | Grijpt in? |
|---|---|---|
| 0: logs | De parser zoekt in het script waar het naartoe logt (`Start-Transcript`, `Out-File`, `Add-Content`); die bestanden worden via SSH opgehaald | Nee |
| 1: wrapper | Het script start via een wrapper met `$ErrorActionPreference = 'Break'` | Alleen bij een fout |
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
- Een crashrapport bij een fout in een al draaiend script.

## Uitvoer

| Wat | Formaat | Waar |
|---|---|---|
| Crashrapport | JSON, één bestand per crash | Beheermachine, één map per server |
| Tracepoint-records | JSON Lines, één record per regel | Beheermachine, één bestand per sessie |

Het wegschrijven zit in één functie, zodat een ander formaat (bijvoorbeeld binair) één functie vervangt.
