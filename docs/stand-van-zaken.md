# Tussentijdse stand van zaken: Trace

**Repo:** https://github.com/nasrlol/tracepoint
**Datum:** 27 december 2026

## Het project

Een debugger voor PowerShell-scripts die op servers draaien. Via SSH vind je de scripts, lees je hun logs, kijk je mee terwijl ze lopen, en zie je bij een fout waar en waarom het misging.

## Waar ik sta

| Mijlpaal | Status | Wat werkt | Wat nog moet |
|---|---|---|---|
| **M1:** de vloot zien | Bijna af | Serverlijst inlezen en controleren, verbinden, scripts vinden op alle servers. Een onbereikbare server geeft een fout met zijn naam en houdt de rest niet op | Servers tegelijk doorzoeken in plaats van een voor een, `Test-TraceServer` |
| **M2:** logs | Bijna af | `Get-TraceLog` haalt via SSH het log op van een script met `Start-Transcript` | Logs van een server opvragen vanuit de prompt |
| **M3:** crashrapport | Mee bezig | Experiment lokaal gelukt: bij een crash worden de regel, callstack en variabelen bewaard | De commando's zelf, en over SSH |
| **M4:** live meekijken | Mee bezig | Proof of concept over SSH op één virtuele machine | Inbouwen in de module |

Voor het crashrapport gebruik ik een breakpoint in plaats van de wrapper uit mijn voorstel: het script hoeft dan niet anders gestart te worden.

M1 en M2 zijn getest op virtuele machines: scripts zoeken op 6 servers plus 1 die bewust uitstaat, logs ophalen op 4 servers. Met één script start ik zoveel testservers als ik wil.

Er zijn 83 Pester-tests (unit, fuzz en integratie) en die slagen lokaal allemaal. In CI draaien ze nog niet, daar ben ik mee bezig.

## Volgende stappen

1. M1 afwerken: parallel zoeken met een tijdslimiet, en `Test-TraceServer`.
2. M2 afwerken: logs van een server vanuit de prompt.
3. M3: het crashrapport, eerst lokaal en dan op de testservers.
4. M4: tracepoints inbouwen in de module.
5. CI herstellen, demo en documentatie.

## AI-gebruik

Ik gebruik Claude Code en Codex voor uitleg, review, tests, documentatie en een deel van de code. Wat ik ermee deed, staat in `docs/ai_gebruik.txt`.
