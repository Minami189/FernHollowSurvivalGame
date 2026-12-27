# Passed as a fixed command. Paths and the expected digest are data, never source.
$ErrorActionPreference = 'Stop'
$stage = $env:FERN_UPDATE_DIR
$root = [IO.Path]::GetDirectoryName($stage)
$archive = [IO.Path]::Combine($stage,'update.zip')
$ready = [IO.Path]::Combine($stage,'ready')
$exe = [IO.Path]::Combine($root,'Fern Hollow.exe')
$names = @('Fern Hollow.exe','Fern Hollow.pck','NOTICES.txt','README.txt')
$moved = @()
$installed = @()
$closed = $false
try {
    $game = Get-Process -Id ([int]$env:FERN_GAME_PID)
    Add-Type -AssemblyName System.IO.Compression
    $stream = [IO.File]::OpenRead($archive)
    try {
        $sha = [Security.Cryptography.SHA256]::Create()
        try { $hash = [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','') }
        finally { $sha.Dispose() }
        if ($hash -ne $env:FERN_UPDATE_HASH) { throw 'Invalid checksum' }
        $stream.Position = 0
        $zip = [IO.Compression.ZipArchive]::new($stream)
        try {
            if ($zip.Entries.Count -ne $names.Count) { throw 'Unexpected package' }
            foreach ($name in $names) {
                $entry = $zip.GetEntry(('Fern Hollow/' + $name))
                if (!$entry -or $entry.Length -le 0 -or $entry.Length -gt 512MB) { throw 'Invalid package file' }
                $file = [IO.File]::Open([IO.Path]::Combine($stage,$name),'CreateNew','Write')
                try {
                    $source = $entry.Open()
                    try { $source.CopyTo($file) } finally { $source.Dispose() }
                    if ($file.Length -ne $entry.Length) { throw 'Incomplete file' }
                } finally { $file.Dispose() }
            }
        } finally { $zip.Dispose() }
    } finally { $stream.Dispose() }
    [IO.File]::WriteAllText($ready,'ready')
    if (!$game.WaitForExit(60000)) { throw 'Game still running' }
    $closed = $true
    foreach ($name in $names) {
        $target = [IO.Path]::Combine($root,$name)
        if ([IO.File]::Exists($target)) {
            [IO.File]::Move($target,[IO.Path]::Combine($stage,$name+'.old'))
            $moved += $name
        }
        [IO.File]::Move([IO.Path]::Combine($stage,$name),$target)
        $installed += $name
    }
    Start-Process -FilePath $exe -WorkingDirectory $root
} catch {
    [IO.File]::WriteAllText([IO.Path]::Combine($stage,'error.txt'),$_.Exception.Message)
    if ($closed) {
        foreach ($name in $installed) { [IO.File]::Delete([IO.Path]::Combine($root,$name)) }
        foreach ($name in $moved) { [IO.File]::Move([IO.Path]::Combine($stage,$name+'.old'),[IO.Path]::Combine($root,$name)) }
        Add-Type -AssemblyName System.Windows.Forms
        [void][Windows.Forms.MessageBox]::Show('Update failed. The previous files have been restored. Close any other copies and try again.','Fern Hollow')
        Start-Process -FilePath $exe -WorkingDirectory $root
    }
    exit 1
}
foreach ($name in $moved) { [IO.File]::Delete([IO.Path]::Combine($stage,$name+'.old')) }
[IO.File]::Delete($ready)
[IO.File]::Delete($archive)
[IO.Directory]::Delete($stage)
