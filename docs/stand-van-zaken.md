# Tussentijdse stand van zaken: Trace

**Repo:** https://github.com/nasrlol/tracepoint

## Het project

Een debugger voor PowerShell-scripts die op servers draaien. Via SSH vind je de scripts, kijk je mee terwijl ze lopen, en zie je bij een fout waar en waarom het misging.

## Wat werkt

- Meekijken in een draaiend script op een andere machine via SSH werkt (getest op één virtuele machine).
- De code is omgezet naar een PowerShell-module.
- Er zijn testscripts om de debugger op uit te proberen.
- Lokaal vind ik alle draaiende PowerShell-scripts, met wie ze draait en welk bestand het is.

## Waar ik nu mee bezig ben

Lokaal is er een minimale impelmentatie. Maar is nog een tekort aan interface en environmnet. Dus zoeken naar scripts, maar dan over SSH op meerdere servers tegelijk.

## Volgende stappen

1. Vijf testservers opzetten als virtuele machines.
2. Scripts zoeken op alle servers tegelijk.
3. Logs van een script ophalen.
4. Bij een crash een rapport maken.
5. Live meekijken in een draaiend script.

## Wat ik geleerd heb

- Ik heb tijd verloren aan een eigen opdrachtregel bouwen, terwijl PowerShell dat zelf al doet. Die heb ik weggegooid.
- Valt de SSH-verbinding weg, dan is alles weg. Daar moet ik nog een oplossing voor bouwen.

## AI-gebruik

Ik gebruik Claude Code voor uitleg, review en het opruimen van code. Wat ik ermee deed, staat in `ai_gebruik.txt`.
