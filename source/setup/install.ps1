# Installs (or with -Remove takes out) SuperGTA v1.2.6 by DannyMZ. INSTALL.cmd and REMOVE.cmd start it; you can read here all it does.
# It goes on the internet for nothing, needs no administrator, and changes nothing outside the folder of the program that runs the game.
#   -Folder  that folder, or a program in it (without: it is looked for)     -Yes  ask nothing (for tests)
param([string]$Folder = '', [switch]$Remove, [switch]$Yes)
Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $PSScriptRoot
$needVise = [version]'0.9.10'
# what the mod is made of, and what versions up to 1.1.0 left in other places
$ours = 'packages\superman', 'mods\stream\superman'
$older = 'mods\scripts\superman_pose', 'plugins\scripts\superman_pose'
foreach ($n in 'fov', 'gore', 'guard', 'view') { $older += "mods\superman_$n.asi", "plugins\superman_$n.asi" }
$settings = 'superman_settings.ini'

function Say([string]$text, [string]$color = 'Gray') { Write-Host "  $text" -ForegroundColor $color }
function Ask([string]$text, [string]$default) { if ($Yes) { return $default }; $a = "$(Read-Host "  $text")".Trim(); if ($a) { $a } else { $default } }
function Stop-Here([string]$text) { Write-Host ''; foreach ($l in $text -split "`n") { Say $l 'Yellow' }; Write-Host ''; exit 1 }
function Test-File([string]$p) { [IO.File]::Exists($p) }
function Test-Dir([string]$p) { [IO.Directory]::Exists($p) }

# ---- the folder of the program that runs the game (VODKA, larp-more-better and the others)
$programs = '^(vodka|larp|cnf-larp|victory|aura|scarlett|thanos|kittygasm|dilih|jaxe|sousa|gimm?zy|minixs|minivi|darner|oceandrive|revictory|nvictory|pengvin|vesper|flint-vi|leonida|sixmoon|xmem|vice|vice-tay|whiskey|foxhound|ditto|kovak|clancy|port|vivid|ravana|leila|xcl|tequila|ririn|hustler|macko|coroq|kelvaroq|cointosser|americas)[\w.-]*\.exe$'
$notThem = 'launcher|setup|install|unins|crash|updat|helper'
function Test-Runner([string]$dir) {
    if (-not (Test-Dir $dir)) { return $false }
    if (Test-File "$dir\vise_core.dll") { return $true }
    [bool](Get-ChildItem -LiteralPath $dir -Filter *.exe -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match $programs -and $_.Name -notmatch $notThem } | Select-Object -First 1)
}
function Get-Runner([string]$dir) {  # DIR itself, or the folder in it that has the program; '' when there is none
    foreach ($d in $dir, "$dir\bin", "$dir\engine", "$dir\runtime") { if (Test-Runner $d) { return [IO.Path]::GetFullPath($d).TrimEnd('\') } }
    ''
}
function Find-Runners {
    $found = New-Object Collections.Generic.List[string]
    $add = { param($d) $r = Get-Runner $d; if ($r -and -not ($found -contains $r)) { $found.Add($r) } }
    # this download was unpacked beside or into it
    $d = $here
    for ($i = 0; $i -lt 3 -and $d; $i++) { & $add $d; $d = Split-Path -Parent $d }
    # VODKA's launcher knows where its program is
    try { & $add (Split-Path -Parent ((Get-Content -LiteralPath "$env:APPDATA\app.skuza.vodka\launcher-config.json" -Raw | ConvertFrom-Json).paths.larpExe)) } catch {}
    # the usual places, two folders deep, a few seconds at most
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $roots = @($env:LOCALAPPDATA, "$env:LOCALAPPDATA\Programs", $env:APPDATA, [Environment]::GetFolderPath('Desktop'), "$env:USERPROFILE\Downloads", [Environment]::GetFolderPath('MyDocuments'))
    $roots += @([IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady } | ForEach-Object { $_.RootDirectory.FullName })
    foreach ($root in $roots) {
        if (-not $root -or -not (Test-Dir $root)) { continue }
        foreach ($a in Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue) {
            if ($clock.Elapsed.TotalSeconds -gt 12) { return $found }
            if ($a.Name -match '^(Windows|ProgramData|Recovery|PerfLogs|\$.*|System Volume Information|Microsoft|Packages|Temp)$') { continue }
            & $add $a.FullName
            foreach ($b in Get-ChildItem -LiteralPath $a.FullName -Directory -ErrorAction SilentlyContinue) { & $add $b.FullName }
        }
    }
    $found
}
function Select-ByHand {
    Say 'Choose the folder with the program that runs the game (vodka.exe, larp.exe ...).' 'White'
    Add-Type -AssemblyName System.Windows.Forms
    $w = New-Object Windows.Forms.FolderBrowserDialog
    $w.Description = 'The folder with the program that runs the game (vodka.exe, larp.exe ...)'
    $w.ShowNewFolderButton = $false
    $top = New-Object Windows.Forms.Form -Property @{ TopMost = $true }
    if ($w.ShowDialog($top) -ne 'OK') { Stop-Here 'Nothing was changed.' }
    if ($w.SelectedPath -match '\.zip(\\|$)' -and -not (Test-Dir $w.SelectedPath)) { Stop-Here "That folder is still inside a zip. Unpack the program that runs your game first, then start this again. Nothing was changed." }
    $r = Get-Runner $w.SelectedPath
    # (one this does not know by name: the player does)
    if (-not $r -and (Get-ChildItem -LiteralPath $w.SelectedPath -Filter *.exe -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch $notThem })) { $r = $w.SelectedPath.TrimEnd('\') }
    if (-not $r) { Stop-Here "No program that runs the game is in $($w.SelectedPath).`nStart this again and choose the folder with vodka.exe, larp.exe or the one you use. Nothing was changed." }
    $r
}
function Select-Runner {
    if ($Folder) {
        $f = $Folder.Trim('"').TrimEnd('\')
        if (Test-File $f) { $f = Split-Path -Parent $f }
        $r = Get-Runner $f
        if (-not $r) { Stop-Here "No program that runs the game is in $f. Nothing was changed." }
        return $r
    }
    Say 'Looking for the program that runs your game ...'
    $all = @(Find-Runners)
    if (-not $all.Count) { Say 'It was not found by itself.' 'Yellow'; return Select-ByHand }
    if ($all.Count -eq 1) {
        Say "Found: $($all[0])" 'White'
        if ((Ask 'Is this the right folder? Enter = yes, N = choose another' 'y') -match '^n') { return Select-ByHand }
        return $all[0]
    }
    Say 'More than one was found:' 'White'
    for ($i = 0; $i -lt $all.Count; $i++) { Say "  $($i + 1)  $($all[$i])" 'White' }
    while ($true) {
        $a = Ask "Which one do you play with? 1 to $($all.Count), or N = choose another" '1'
        if ($a -match '^n') { return Select-ByHand }
        if ($a -match '^\d{1,3}$' -and [int]$a -ge 1 -and [int]$a -le $all.Count) { return $all[[int]$a - 1] }
    }
}
function Wait-Closed([string]$dir) {
    while ($true) {
        $run = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $p = $null; try { $p = $_.Path } catch {}; $p -and (Split-Path -Parent $p) -ieq $dir -and (Split-Path -Leaf $p) -notmatch $notThem })
        if (-not $run.Count) { return }
        if ($Yes) { Stop-Here "The game is running ($($run[0].ProcessName)). Close it first. Nothing was changed." }
        Say "The game is running ($($run[0].ProcessName)). Close it, then press Enter." 'Yellow'
        $null = Read-Host
    }
}

# ---- VISE, which runs the mod
function Test-Vise([string]$dir) {  # '' when it is there and new enough, else what is wrong
    foreach ($f in 'xinput1_4.dll', 'vise_core.dll', 'ViceHook.dll', 'plugins\vise-luau.asi', 'plugins\vise-vfs.asi') { if (-not (Test-File "$dir\$f")) { return "VISE is not installed (no $f)" } }
    $v = $null
    try { $v = [version](Get-Content -LiteralPath "$dir\vise-bundle.json" -Raw | ConvertFrom-Json).version } catch {}
    if (-not $v) { return 'your VISE is an old one' }
    if ($v -lt $needVise) { return "your VISE is version $v, the mod needs $needVise" }
    ''
}
function Test-SwitchedOff([string]$dir) {  # by the launcher's switches: a file has its name with .disabled, or is in plugins\.disabled
    foreach ($f in 'xinput1_4.dll', 'vise_core.dll', 'ViceHook.dll', 'plugins\vise-luau.asi', 'plugins\vise-vfs.asi') {
        if (-not (Test-File "$dir\$f") -and ((Test-File "$dir\$f.disabled") -or (Test-File "$dir\plugins\.disabled\$(Split-Path -Leaf $f)"))) { return $f }
    }
    ''
}
function Install-Vise([string]$dir) {  # by its own installer, which keeps the player's mods and settings and takes everything back when it fails
    $zip = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'VISE-Runner-Bundle-*.zip' -ErrorAction SilentlyContinue)
    if (-not $zip.Count) { Stop-Here "The file with VISE is missing in the folder setup. Unpack the whole download again." }
    $t = Join-Path ([IO.Path]::GetTempPath()) "superman-vise-$PID"
    try {
        Expand-Archive -LiteralPath $zip[0].FullName -DestinationPath $t -Force
        $cmd = @(Get-ChildItem -LiteralPath $t -Recurse -Filter 'Install-VISE.cmd')[0].FullName
        # VISE's own trainer menu only for those who have it: SuperGTA does not need it, and its F4 is Kerosene's and ViceMenu's key too
        $menu = if (Test-File "$dir\plugins\vise-menu.asi") { 'vise' } else { 'none' }
        $log = & $cmd /install $dir -Menu $menu 2>&1 | ForEach-Object { "$_" }
        $code = $LASTEXITCODE
    } finally { Remove-Item -LiteralPath $t -Recurse -Force -ErrorAction SilentlyContinue }
    $bad = Test-Vise $dir
    if ($code -or $bad) { $log | Select-Object -Last 12 | ForEach-Object { Say $_ }; Stop-Here "VISE could not be installed: $bad`nGet it from https://github.com/letilav0/VISE/releases, install it, then start this again." }
}
function Set-ViseIni([string]$dir) {  # the two lines of vise.ini with which nothing of the mod could be drawn
    $p = "$dir\vise.ini"
    if (-not (Test-File $p)) { return }
    $old = [IO.File]::ReadAllText($p)
    $new = $old -replace '(?im)^([ \t]*enable_overlay[ \t]*=[ \t]*)(false|0|no|off)\b', '${1}true' -replace '(?im)^([ \t]*frame_gen_compat[ \t]*=[ \t]*)safe\b', '${1}auto'
    if ($new -ceq $old) { return }
    Copy-Item -LiteralPath $p "$p.before-superman" -Force
    [IO.File]::WriteAllText($p, $new)
    Say 'Turned VISE''s overlay on in vise.ini (the old file is vise.ini.before-superman).'
}

# ---- the mod's files
function Get-Parts([string]$dir) {  # everything of any version of the mod that is in DIR
    $all = @($ours + $older | ForEach-Object { "$dir\$_" })
    if ((Split-Path -Leaf $dir) -ieq 'bin') { $up = Split-Path -Parent $dir; $all += @($older | Where-Object { $_ -like 'mods\*' } | ForEach-Object { "$up\$_" }) + "$up\mods\stream\superman" }
    @($all | Where-Object { Test-Path -LiteralPath $_ })
}
function Test-Copy([string]$from, [string]$to) {  # the first file that is missing or different, or ''
    foreach ($f in Get-ChildItem -LiteralPath $from -Recurse -File) {
        $t = $to + $f.FullName.Substring($from.Length)
        if (-not (Test-File $t) -or (Get-FileHash -LiteralPath $t).Hash -ne (Get-FileHash -LiteralPath $f.FullName).Hash) { return $t }
    }
    ''
}
function Move-Whole([string]$from, [string]$to) { if (Test-Dir $from) { [IO.Directory]::Move($from, $to) } else { [IO.File]::Move($from, $to) } }  # all of it or, when a file is in use, nothing
function Install-Mod([string]$dir) {
    $keep = "$dir\superman_old"  # (the version before, until this one is in: back it goes when something fails)
    $back = New-Object Collections.Generic.List[object]
    $copying = $false  # (before that, what is in the mod's places is still the version before)
    if (Test-Dir $keep) { Remove-Item -LiteralPath $keep -Recurse -Force }
    try {
        $i = 0
        foreach ($p in Get-Parts $dir) {
            $null = New-Item -ItemType Directory -Force $keep
            $to = "$keep\$((++$i))_$(Split-Path -Leaf $p)"
            Move-Whole $p $to
            $back.Add(@($p, $to))
        }
        $copying = $true
        foreach ($p in $ours) {
            $null = New-Item -ItemType Directory -Force (Split-Path -Parent "$dir\$p")
            Copy-Item -LiteralPath "$here\$p" "$dir\$p" -Recurse
        }
        Start-Sleep -Milliseconds 1500  # (a virus scanner that takes a file away has done it by then)
        foreach ($p in $ours) {
            $bad = Test-Copy "$here\$p" "$dir\$p"
            if ($bad) { throw "$bad is not as it should be. Did Windows Defender or another virus scanner take it away? Its history says so." }
        }
    } catch {
        $why = "$($_.Exception.Message)"
        try {
            foreach ($p in $ours) { if ($copying -and (Test-Path -LiteralPath "$dir\$p")) { Remove-Item -LiteralPath "$dir\$p" -Recurse -Force } }
            foreach ($b in $back) { Move-Whole $b[1] $b[0] }
            if (Test-Dir $keep) { Remove-Item -LiteralPath $keep -Recurse -Force }
        } catch { $why += "`nWhat you had before is in $keep." }
        Stop-Here "The mod is NOT installed: $why"
    }
    # 1.1.0 with larp-more-better kept the settings beside "bin" (those in "mods" the mod takes over by itself)
    $was = Join-Path (Split-Path -Parent $dir) "mods\$settings"
    if ((Split-Path -Leaf $dir) -ieq 'bin' -and (Test-File $was) -and -not (Test-File "$dir\$settings")) { Copy-Item -LiteralPath $was "$dir\$settings" }
    if ($back.Count) { Remove-Item -LiteralPath $keep -Recurse -Force }
}

# ---- start
Write-Host ''
Say 'SuperGTA v1.2.6 by DannyMZ' 'Cyan'
Write-Host ''
try {
    if (-not $Remove -and -not ((Test-Dir "$here\packages\superman") -and (Test-Dir "$here\mods\stream\superman"))) { Stop-Here "The mod's folders are not beside INSTALL.cmd. Unpack the whole download (right click on it, Extract all), then start INSTALL.cmd in the new folder." }
    $dir = Select-Runner
    if ($here -ieq $dir) { Stop-Here "This download is unpacked right into the game's folder. Unpack it into a folder of its own, for example in Downloads, and start INSTALL.cmd there.`nNothing was changed." }
    Wait-Closed $dir
    if ($Remove) {
        $parts = @(Get-Parts $dir)
        if (-not $parts.Count) { Stop-Here "The mod is not in $dir." }
        if ((Ask "Take SuperGTA out of $dir ? Enter = yes, N = no" 'y') -match '^n') { Stop-Here 'Nothing was changed.' }
        $parts | ForEach-Object { Remove-Item -LiteralPath $_ -Recurse -Force }
        if (Test-File "$dir\$settings") {
            if ((Ask 'Keep your settings for next time? Enter = yes, N = no' 'y') -match '^n') { Remove-Item -LiteralPath "$dir\$settings" }
        }
        Write-Host ''
        Say 'SuperGTA is out. VISE and your other mods are still there.' 'Green'
        Write-Host ''
        exit 0
    }
    $off = Test-SwitchedOff $dir
    if ($off) { Stop-Here "VISE is there but switched off ($off). Switch it on in your launcher (VODKA: Mods, VISE), then start this again.`nNothing was changed." }
    $why = Test-Vise $dir
    if ($why) {
        Say "$($why.Substring(0, 1).ToUpper() + $why.Substring(1)). Installing VISE $needVise ..."
        Install-Vise $dir
        Say 'VISE is in.' 'Green'
    } else { Say 'VISE is there.' 'Green' }
    Say 'Copying the mod ...'
    Install-Mod $dir
    Set-ViseIni $dir
    Write-Host ''
    Say 'DONE. SuperGTA is installed.' 'Green'
    Say 'Start the game as always. The menu opens by itself the first time, later with M. Choose "Powers" in it.' 'White'
    Say 'If you like the mod you can tip DannyMZ: https://ko-fi.com/dannymz' 'White'
    Write-Host ''
    exit 0
} catch [UnauthorizedAccessException] {
    Stop-Here "Windows does not let this write there: $($_.Exception.Message)`nClose the game and its launcher and try again. If it still happens: right click INSTALL.cmd, Run as administrator."
} catch { Stop-Here "Something went wrong: $($_.Exception.Message)" }
