# Etappe 13: Sicherung von Datenbank und Fotos auf den PC
# Aufruf im Repo-Ordner (Terminal in VS Code):
#   powershell -ExecutionPolicy Bypass -File scripts\sicherung.ps1 -Ziel D:\Sicherung\homepage
# Legt darin einen Ordner mit dem heutigen Datum an: datenbank.dump und fotos\...
# Enthält keine Passwörter: pg_dump fragt das Passwort von backup_reader jedes Mal ab,
# das Foto-Skript fragt die Admin-Anmeldung mit Code aus der Authenticator-App ab.
param(
    [Parameter(Mandatory = $true)][string]$Ziel
)
$ErrorActionPreference = 'Stop'

# Supabase -> Connect -> Session pooler, Benutzer backup_reader.<project-ref> statt postgres.<project-ref>, ohne Passwort
$Verbindung = 'postgresql://backup_reader.wllhgmfuzxobylxjoyri@aws-0-eu-west-1.pooler.supabase.com:5432/postgres'

# Schutz: nie in den Repo-Ordner sichern (Sicherungen gehören nie ins öffentliche Repository)
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$zielAbs = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Ziel).TrimEnd('\', '/')
if ($zielAbs -eq $repo -or $zielAbs.StartsWith($repo + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Der Zielordner liegt im Repo-Ordner. Bitte einen Ordner außerhalb wählen.'
}
# pg_dump suchen: erst im PATH, sonst im Installationsordner von PostgreSQL (neueste Version)
$pgDump = Get-Command pg_dump -ErrorAction SilentlyContinue
if ($pgDump) {
    $pgDump = $pgDump.Source
} else {
    $pgDump = Get-ChildItem 'C:\Program Files\PostgreSQL\*\bin\pg_dump.exe' -ErrorAction SilentlyContinue |
        Sort-Object { [int]$_.Directory.Parent.Name } -Descending |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $pgDump) { throw 'pg_dump nicht gefunden. Bitte die PostgreSQL-Kommandozeilenwerkzeuge installieren.' }

$ordner = Join-Path $zielAbs (Get-Date -Format 'yyyy-MM-dd')
if (Test-Path $ordner) { throw "Den Ordner $ordner gibt es schon. Bitte umbenennen oder löschen." }
New-Item -ItemType Directory -Path $ordner -Force | Out-Null

Write-Host '1/2 Datenbank sichern (Passwort von backup_reader eingeben) ...'
& $pgDump $Verbindung --password --format=custom --schema=public --schema=private --schema=auth --schema=storage --file (Join-Path $ordner 'datenbank.dump')
if ($LASTEXITCODE -ne 0) { throw "pg_dump ist fehlgeschlagen (Code $LASTEXITCODE)." }

Write-Host '2/2 Fotos sichern (Anmeldung als Admin mit Code aus der App) ...'
Push-Location $repo
try {
    node --env-file=.env scripts/fotos-sichern.mjs (Join-Path $ordner 'fotos')
    if ($LASTEXITCODE -ne 0) { throw "Fotos sichern ist fehlgeschlagen (Code $LASTEXITCODE)." }
} finally {
    Pop-Location
}

Write-Host "Fertig: $ordner"
