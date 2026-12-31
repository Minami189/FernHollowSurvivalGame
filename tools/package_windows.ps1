param(
    [Parameter(Mandatory)][string]$Godot,
    [Parameter(Mandatory)][string]$OutputDirectory
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$destination = New-Item -ItemType Directory -Force -Path $OutputDirectory
$stage = New-Item -ItemType Directory -Path (Join-Path $destination.FullName ([guid]::NewGuid().ToString('N')))
$folder = New-Item -ItemType Directory -Path (Join-Path $stage.FullName 'Fern Hollow')
$exe = Join-Path $folder.FullName 'Fern Hollow.exe'
$notices = Join-Path $folder.FullName 'NOTICES.txt'
$zip = Join-Path $destination.FullName 'Fern-Hollow-Windows.zip'

function Invoke-GodotBuild([string[]]$Options) {
    $log = & $Godot --headless --path $root @Options 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0 -or $log -match 'ERROR:') { throw $log }
}

$profilePath = $env:APPDATA
try {
    # Import before starting the game on a clean checkout.
    Invoke-GodotBuild -Options @('--import')
    & (Join-Path $root 'tests/smoke.ps1') -Godot $Godot
    Invoke-GodotBuild -Options @('--export-release','Windows Playtest',$exe)
    Push-Location -LiteralPath $folder.FullName
    try {
        $check = & $Godot --headless --main-pack 'Fern Hollow.pck' --script "$root/tools/check_packed_art.gd" -- $root 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0 -or $check -notmatch 'Packed art verified') { throw $check }
    } finally { Pop-Location }
    Invoke-GodotBuild -Options @('--script','res://tools/notices.gd','--',$notices)
    if ((Get-Item -LiteralPath $notices).Length -eq 0) { throw 'Missing Godot notices' }
    Get-Content -LiteralPath (Join-Path $root 'docs/AUDIO_CREDITS.md') -Raw -Encoding utf8 |
        Add-Content -LiteralPath $notices -Encoding utf8
    Copy-Item -LiteralPath (Join-Path $root 'docs/WINDOWS_README.txt') -Destination (Join-Path $folder.FullName 'README.txt')

    $env:APPDATA = (New-Item -ItemType Directory -Path (Join-Path $stage.FullName 'test-profile')).FullName
    $arguments = '--headless --verbose --log-file "../launch.log" --quit-after 10'
    if ($env:GITHUB_ACTIONS -eq 'true') { $arguments += ' -- --check-updater' }
    $process = Start-Process -FilePath $exe -WorkingDirectory $folder.FullName -WindowStyle Hidden -PassThru -Wait -ArgumentList $arguments
    $log = Get-Content -Raw -LiteralPath (Join-Path $stage.FullName 'launch.log')
    if ($process.ExitCode -ne 0 -or $log -match 'ERROR:' -or $log -notmatch 'res://scenes/main.tscn') { throw $log }
    if ($env:GITHUB_ACTIONS -eq 'true' -and !$log.Contains("Windows updater ready $env:GITHUB_RUN_NUMBER.$env:GITHUB_RUN_ATTEMPT")) { throw $log }

    Compress-Archive -LiteralPath $folder.FullName -DestinationPath $zip -CompressionLevel Optimal -Force
    $archive = [IO.Compression.ZipFile]::OpenRead($zip)
    try {
        $expected = @('Fern Hollow.exe','Fern Hollow.pck','README.txt','NOTICES.txt')
        if ($archive.Entries.Count -ne 4) { throw 'Unexpected archive contents' }
        foreach ($entry in $archive.Entries) {
            if ($entry.Name -notin $expected -or $entry.Length -eq 0) { throw "Invalid entry $($entry.FullName)" }
        }
    } finally { $archive.Dispose() }
    Get-FileHash -LiteralPath $zip -Algorithm SHA256
} finally {
    $env:APPDATA = $profilePath
}
