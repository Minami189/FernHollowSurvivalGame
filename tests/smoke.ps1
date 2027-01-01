param([string]$Godot = 'godot')
$root = Split-Path $PSScriptRoot
New-Item -ItemType Directory -Force (Join-Path $root ".godot") | Out-Null
foreach ($mode in 'game','editor') {
    $options = @('--headless','--path',$root,'--verbose','--log-file',(Join-Path $root '.godot/smoke.log'))
    if ($mode -eq 'editor') { $options += '--editor','--quit','--dap-port','17286','--lsp-port','17285' }
    else { $options += '--quit-after','3' }
    $previousData = $env:APPDATA
    try {
        if ($mode -eq 'game') { $env:APPDATA = Join-Path $root '.godot/smoke-profile' }
        $log = & $Godot @options 2>&1 | Out-String
    } finally { $env:APPDATA = $previousData }
    if ($LASTEXITCODE -ne 0 -or $log -match 'ERROR:' -or $log -notmatch 'Godot Engine v4\.8\.stable') { throw $log }
    if ($mode -eq 'game' -and $log -notmatch 'Loading resource: res://scenes/main.tscn') { throw $log }
    Write-Output "$mode passed"
}


foreach ($scenario in 'saves','party','hybrids','frontier','journey_menu','playtest','mixer','field_update','trials','network_motion','crossroads','progression','floodplain','winter','guardians','inventory','rebalance','homestead','mouse_actions','gourmet','foliage_contact','daily_giants','night_traits','night_roles','modifier_menu','aggro','plant_decay','plant_box','light_wire','recovery','interface','catalog_ui','touch_controls','touch_journey') {
    $log = & $Godot --headless --path $root --fixed-fps 60 --script "res://tests/$scenario.gd" --quit-after 800 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0 -or $log -match 'ERROR:|FAIL ' -or $log -notmatch 'PASS ') { throw $log }
    Write-Output "$scenario passed"
}


$log = & $Godot --headless --path $root --fixed-fps 60 --script res://tests/raid.gd --quit-after 3300 2>&1 | Out-String
if ($LASTEXITCODE -ne 0 -or $log -match 'ERROR:|FAIL ' -or $log -notmatch 'PASS night 11') { throw $log }
Write-Output "night escalation passed"

$token = 'run_' + [Guid]::NewGuid().ToString('N')
foreach ($step in 'write','resume') {
    $log = & $Godot --headless --path $root --fixed-fps 60 --script res://tests/journey.gd --quit-after 120 -- $step $token 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0 -or $log -match 'ERROR:|FAIL ' -or ($step -eq 'resume' -and $log -notmatch 'PASS process restart')) { throw $log }
}
Write-Output "save and quit passed"
