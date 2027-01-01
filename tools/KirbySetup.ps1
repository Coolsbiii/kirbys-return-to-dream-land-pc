<#
  Kirby's Return to Dream Land Deluxe on PC - the one-window setup.

  Double-click Setup.bat (or Play.bat). The window does the whole job by itself:

    1. downloads the game files from the kirby-dump release (three zips, ~5.35 GB), resuming a part
       that was cut off;
    2. unpacks them into <this folder>\game (exefs + romfs);
    3. runs lasrecomp.exe --prepare, which builds the game code from those files (once, 10-30 min);
    4. the Play button starts the game.

  Every step shows a progress bar, the numbers behind it and about how many minutes are left.
  The choice of folders is kept in %LOCALAPPDATA%\KirbyPC\setup.ini, so the next start opens ready
  to play. Nothing is hidden: setup-log.txt beside the exe has every line, larecomp.log the game's.
#>
param([switch]$NoWindow)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.Windows.Forms.Application]::EnableVisualStyles()

$here = $PSScriptRoot
if (-not (Test-Path -LiteralPath (Join-Path $here 'lasrecomp.exe'))) { $here = Split-Path -Parent $PSScriptRoot }  # (in the sources: tools\..)
$exe = Join-Path $here 'lasrecomp.exe'
$game = Join-Path $here 'game'
$data = Join-Path $here 'data'
$logFile = Join-Path $here 'setup-log.txt'
$stateDir = Join-Path $env:LOCALAPPDATA 'KirbyPC'
$cache = Join-Path $stateDir 'parts'
$ini = Join-Path $stateDir 'setup.ini'
[void][System.IO.Directory]::CreateDirectory($stateDir)
[void][System.IO.Directory]::CreateDirectory($cache)

$repo = 'Coolsbiii/kirbys-return-to-dream-land-pc'
$tag = 'kirby-dump'
$parts = @('dump-part-00.zip', 'dump-part-01.zip', 'dump-part-02.zip')
$partBytes = @(1886521634, 1817775346, 1651830019)   # what the release says; the server's length wins

function Log([string]$line) {
    $t = (Get-Date).ToString('HH:mm:ss')
    [System.IO.File]::AppendAllText($logFile, "$t $line`r`n")
}

function Read-Memo([string]$key) {
    if (-not (Test-Path -LiteralPath $ini)) { return '' }
    foreach ($l in Get-Content -LiteralPath $ini) {
        $kv = $l -split '=', 2
        if ($kv.Count -eq 2 -and $kv[0].Trim() -eq $key) { return $kv[1].Trim() }
    }
    return ''
}
function Write-Memo([string]$key, [string]$value) {
    $kept = @()
    if (Test-Path -LiteralPath $ini) {
        $kept = @(Get-Content -LiteralPath $ini | Where-Object { ($_ -split '=', 2)[0].Trim() -ne $key })
    }
    $kept += "$key=$value"
    Set-Content -LiteralPath $ini -Value $kept -Encoding ASCII
}

if ((Read-Memo 'game') -and (Test-Path -LiteralPath (Read-Memo 'game'))) { $game = Read-Memo 'game' }
if ((Read-Memo 'data') -and (Test-Path -LiteralPath (Read-Memo 'data'))) { $data = Read-Memo 'data' }

function Test-GameFiles([string]$dir) {
    return (Test-Path -LiteralPath (Join-Path $dir 'exefs\main')) -and (Test-Path -LiteralPath (Join-Path $dir 'romfs'))
}
function Test-Built {
    return (Test-Path -LiteralPath (Join-Path $data 'lasgame.dll')) -or (Test-Path -LiteralPath (Join-Path $game 'lasgame.dll'))
}

# ---------------------------------------------------------------- the window
$form = New-Object System.Windows.Forms.Form
$form.Text = "Kirby's Return to Dream Land Deluxe - setup"
$form.ClientSize = New-Object System.Drawing.Size(660, 420)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.BackColor = [System.Drawing.Color]::FromArgb(250, 250, 252)
$form.Font = New-Object System.Drawing.Font('Segoe UI', 10)

$head = New-Object System.Windows.Forms.Label
$head.Text = "Kirby's Return to Dream Land Deluxe"
$head.Font = New-Object System.Drawing.Font('Segoe UI', 17, [System.Drawing.FontStyle]::Bold)
$head.Location = New-Object System.Drawing.Point(24, 16)
$head.Size = New-Object System.Drawing.Size(612, 36)
$form.Controls.Add($head)

$sub = New-Object System.Windows.Forms.Label
$sub.Text = 'Setup does everything by itself: it gets the game files, builds the game code, then you play.'
$sub.ForeColor = [System.Drawing.Color]::FromArgb(90, 90, 100)
$sub.Location = New-Object System.Drawing.Point(26, 54)
$sub.Size = New-Object System.Drawing.Size(612, 24)
$form.Controls.Add($sub)

$stepLabel = New-Object System.Windows.Forms.Label
$stepLabel.Text = 'Checking your PC...'
$stepLabel.Font = New-Object System.Drawing.Font('Segoe UI', 12, [System.Drawing.FontStyle]::Bold)
$stepLabel.Location = New-Object System.Drawing.Point(24, 96)
$stepLabel.Size = New-Object System.Drawing.Size(612, 30)
$form.Controls.Add($stepLabel)

$detailLabel = New-Object System.Windows.Forms.Label
$detailLabel.Text = ''
$detailLabel.ForeColor = [System.Drawing.Color]::FromArgb(60, 60, 70)
$detailLabel.Location = New-Object System.Drawing.Point(26, 128)
$detailLabel.Size = New-Object System.Drawing.Size(612, 44)
$form.Controls.Add($detailLabel)

$bar = New-Object System.Windows.Forms.ProgressBar
$bar.Location = New-Object System.Drawing.Point(26, 178)
$bar.Size = New-Object System.Drawing.Size(608, 22)
$bar.Style = 'Continuous'
$bar.Minimum = 0
$bar.Maximum = 1000
$form.Controls.Add($bar)

$timeLabel = New-Object System.Windows.Forms.Label
$timeLabel.Text = ''
$timeLabel.ForeColor = [System.Drawing.Color]::FromArgb(90, 90, 100)
$timeLabel.Location = New-Object System.Drawing.Point(26, 204)
$timeLabel.Size = New-Object System.Drawing.Size(608, 22)
$form.Controls.Add($timeLabel)

$goodLabel = New-Object System.Windows.Forms.Label
$goodLabel.Text = ''
$goodLabel.ForeColor = [System.Drawing.Color]::FromArgb(20, 120, 60)
$goodLabel.Font = New-Object System.Drawing.Font('Segoe UI', 10.5, [System.Drawing.FontStyle]::Bold)
$goodLabel.Location = New-Object System.Drawing.Point(26, 236)
$goodLabel.Size = New-Object System.Drawing.Size(608, 24)
$form.Controls.Add($goodLabel)

$badLabel = New-Object System.Windows.Forms.Label
$badLabel.Text = ''
$badLabel.ForeColor = [System.Drawing.Color]::FromArgb(170, 40, 30)
$badLabel.Location = New-Object System.Drawing.Point(26, 260)
$badLabel.Size = New-Object System.Drawing.Size(608, 56)
$form.Controls.Add($badLabel)

$playBtn = New-Object System.Windows.Forms.Button
$playBtn.Text = 'Play'
$playBtn.Font = New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold)
$playBtn.Location = New-Object System.Drawing.Point(26, 330)
$playBtn.Size = New-Object System.Drawing.Size(300, 60)
$playBtn.BackColor = [System.Drawing.Color]::FromArgb(255, 205, 60)
$playBtn.FlatStyle = 'Flat'
$playBtn.Enabled = $false
$form.Controls.Add($playBtn)

$setupBtn = New-Object System.Windows.Forms.Button
$setupBtn.Text = 'Set it up'
$setupBtn.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
$setupBtn.Location = New-Object System.Drawing.Point(338, 330)
$setupBtn.Size = New-Object System.Drawing.Size(146, 60)
$form.Controls.Add($setupBtn)

$folderBtn = New-Object System.Windows.Forms.Button
$folderBtn.Text = 'Open folder'
$folderBtn.Location = New-Object System.Drawing.Point(494, 330)
$folderBtn.Size = New-Object System.Drawing.Size(140, 60)
$form.Controls.Add($folderBtn)

function Set-Step([string]$step, [string]$detail) {
    $stepLabel.Text = $step
    if ($null -ne $detail) { $detailLabel.Text = $detail }
    $form.Refresh()
}
function Set-Progress([double]$frac, [string]$left) {
    if ($frac -lt 0) { $frac = 0 }
    if ($frac -gt 1) { $frac = 1 }
    $bar.Value = [int]($frac * 1000)
    $timeLabel.Text = $left
    $form.Refresh()
}
function Pump { [System.Windows.Forms.Application]::DoEvents() }

function Get-FolderSize([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return [int64]0 }
    return [int64]((Get-ChildItem -LiteralPath $path -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum)
}

# ---------------------------------------------------------------- step 1: the game files
function Get-Part([int]$i) {
    $name = $parts[$i]
    $dest = Join-Path $cache $name
    $ok = Join-Path $cache ($name + '.ok')
    if ((Test-Path -LiteralPath $ok) -and (Test-Path -LiteralPath $dest) -and ((Get-Item -LiteralPath $dest).Length -eq $partBytes[$i])) {
        Log "part $name already here"
        return $dest
    }
    $url = "https://github.com/$repo/releases/download/$tag/$name"
    $have = [int64]0
    if (Test-Path -LiteralPath $dest) { $have = (Get-Item -LiteralPath $dest).Length }
    $req = [System.Net.HttpWebRequest]::Create($url)
    $req.UserAgent = 'KirbyRTDLPC-setup'
    $req.Timeout = 60000
    if ($have -gt 0 -and $have -lt $partBytes[$i]) { $req.AddRange($have) }
    elseif ($have -ge $partBytes[$i] -and $have -gt 0) { Remove-Item -LiteralPath $dest -Force; $have = 0 }
    $resp = $req.GetResponse()
    $total = $resp.ContentLength
    if ($resp.StatusCode -ne [System.Net.HttpStatusCode]::PartialContent) { $have = 0 }
    if ($total -le 0) { $total = [int64]($partBytes[$i] - $have) }
    $mode = if ($have -gt 0) { [System.IO.FileMode]::Append } else { [System.IO.FileMode]::Create }
    $out = New-Object System.IO.FileStream($dest, $mode, [System.IO.FileAccess]::Write)
    $in = $resp.GetResponseStream()
    $buf = New-Object byte[] (1MB)
    $done = [int64]$have
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $last = 0
    try {
        while (($n = $in.Read($buf, 0, $buf.Length)) -gt 0) {
            $out.Write($buf, 0, $n)
            $done += $n
            $now = $sw.ElapsedMilliseconds
            if ($now - $last -gt 400) {
                $last = $now
                $speed = $done / [Math]::Max(0.001, $sw.Elapsed.TotalSeconds)
                $left = ($partBytes[$i] - $done) / [Math]::Max(1, $speed)
                $share = ($i + ($done / [double]$partBytes[$i])) / $parts.Count
                Set-Progress ($share * 0.45) ("{0:N1} of {1:N1} GB  -  {2:N1} MB/s  -  about {3} left" -f ($done / 1GB), ($partBytes[$i] / 1GB), ($speed / 1MB), (Format-Left $left))
                Pump
            }
        }
    } finally {
        $out.Close(); $in.Close(); $resp.Close()
    }
    [System.IO.File]::WriteAllText($ok, "$($partBytes[$i])")
    return $dest
}

function Format-Left([double]$seconds) {
    if ($seconds -lt 0 -or [double]::IsNaN($seconds) -or [double]::IsInfinity($seconds)) { return 'a while' }
    if ($seconds -lt 60) { return ("{0:N0} seconds" -f [Math]::Max(1, $seconds)) }
    $m = [Math]::Ceiling($seconds / 60)
    if ($m -lt 60) { return ("{0} minute{1}" -f $m, $(if ($m -eq 1) { '' } else { 's' })) }
    return ("{0} h {1} min" -f [Math]::Floor($m / 60), ($m % 60))
}

function Expand-Part([string]$zipPath, [string]$into, [double]$baseShare, [double]$share) {
    $zip = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
    try {
        $all = [int64]0
        foreach ($e in $zip.Entries) { $all += $e.Length }
        $done = [int64]0
        $n = 0
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        foreach ($e in $zip.Entries) {
            if ($e.Name -eq '') { continue }   # a folder entry: created with its files
            $rel = $e.FullName -replace '/', '\'
            if ($rel -match '(^|\\)\.\.(\\|$)' -or [System.IO.Path]::IsPathRooted($rel)) { continue }
            $target = Join-Path $into $rel
            if (-not (Test-Path -LiteralPath (Split-Path -Parent $target))) {
                [void][System.IO.Directory]::CreateDirectory((Split-Path -Parent $target))
            }
            if ((Test-Path -LiteralPath $target) -and ((Get-Item -LiteralPath $target).Length -eq $e.Length)) {
                $done += $e.Length; continue      # a file from a re-run: already there
            }
            [System.IO.Compression.ZipFileExtensions]::ExtractToFile($e, $target, $true)
            $done += $e.Length
            $n++
            if (($n % 40) -eq 0 -and $all -gt 0) {
                $f = $done / [double]$all
                $speed = $done / [Math]::Max(0.001, $sw.Elapsed.TotalSeconds)
                $left = ($all - $done) / [Math]::Max(1, $speed)
                Set-Progress ($baseShare + $f * $share) ("unpacking {0:N1} of {1:N1} GB  -  about {2} left" -f ($done / 1GB), ($all / 1GB), (Format-Left $left))
                Pump
            }
        }
    } finally { $zip.Dispose() }
}

# ---------------------------------------------------------------- step 2: the build (lasrecomp --prepare)
$script:proc = $null
$script:progressPath = Join-Path $stateDir 'prepare-progress.txt'
$script:buildStart = [DateTime]::MinValue

function Start-Build {
    Set-Step 'Building the game code (once)' 'The game''s own code is translated and compiled with the bundled compiler. About 10 minutes on a fast PC, up to 30 on a slow laptop. Close the window and the next start carries on from what is already built.'
    Set-Progress 0.55 'starting the build...'
    if (Test-Path -LiteralPath $script:progressPath) { Remove-Item -LiteralPath $script:progressPath -Force }
    $argv = @('--prepare', '--data-dir', ('"' + $data + '"'), '--game-files', ('"' + $game + '"'), '--no-update-check')
    Log ("lasrecomp " + ($argv -join ' '))
    $script:proc = Start-Process -FilePath $exe -ArgumentList $argv -PassThru -WindowStyle Hidden `
        -RedirectStandardOutput $script:progressPath -RedirectStandardError (Join-Path $stateDir 'prepare-err.txt')
    $script:buildStart = Get-Date
}

function Step-Build {
    if ($null -eq $script:proc) { return $false }
    if (Test-Path -LiteralPath $script:progressPath) {
        foreach ($line in @(Get-Content -LiteralPath $script:progressPath -ErrorAction SilentlyContinue)) {
            if ($line -match '^progress\s+([0-9.]+)\s+(.*)$') {
                $f = [double]$Matches[1]
                if ($f -lt 0) { $f = 0 }
                if ($f -gt 1) { $f = 1 }
                $el = ((Get-Date) - $script:buildStart).TotalSeconds
                $left = ''
                if ($f -gt 0.02 -and $f -lt 0.999) { $left = '  -  about ' + (Format-Left ($el * (1 - $f) / $f)) + ' left' }
                Set-Progress (0.55 + $f * 0.45) ("{0}  ({1:P0}){2}" -f $Matches[2], $f, $left)
                Pump
            } elseif ($line -match '^error\s+(.*)$') {
                $script:lastError = $Matches[1]
            }
        }
    }
    if ($script:proc.HasExited) {
        $code = $script:proc.ExitCode
        $script:proc = $null
        Log "prepare exit $code"
        if ($code -eq 0) { return $true }
        if (-not $script:lastError) {
            $err = Join-Path $stateDir 'prepare-err.txt'
            if (Test-Path -LiteralPath $err) { $script:lastError = ((Get-Content -LiteralPath $err -Tail 4) -join ' ') }
            if (-not $script:lastError) { $script:lastError = "the build stopped (exit $code). The log is setup-log.txt and larecomp.log." }
        }
        return $false
    }
    return $null     # still running
}

# ---------------------------------------------------------------- the whole run
function Invoke-Setup {
    $setupBtn.Enabled = $false
    $playBtn.Enabled = $false
    $badLabel.Text = ''
    $goodLabel.Text = ''
    try {
        # 0 - the machine
        Set-Step 'Checking your PC...' ''
        Set-Progress 0.02 ''
        Pump
        $free = [int64]((Get-PSDrive -Name ($here.Substring(0, 1))).Free)
        Log "free on $($here.Substring(0,1)): $([Math]::Round($free/1GB,1)) GB"
        if ($free -lt 14GB) {
            $badLabel.Text = "Only $([Math]::Round($free/1GB,1)) GB free on $($here.Substring(0,1)): - setup needs about 14 GB (5.35 GB of game files, their copy in the data folder, and the built game code). Free some space, then press Set it up again."
            $setupBtn.Enabled = $true
            return
        }
        if (-not (Test-Path -LiteralPath $exe)) { throw "lasrecomp.exe is not beside this script ($here). Unzip the whole setup zip and run Setup.bat from inside it." }

        # 1 - the game files
        if (-not (Test-GameFiles $game)) {
            Set-Step ('Step 1 of 2 - getting the game files') 'Three downloads, about 5.35 GB in all. They come from the project release; the first one is the long one.'
            Set-Progress 0.04 'connecting...'
            Pump
            [void][System.IO.Directory]::CreateDirectory($game)
            for ($i = 0; $i -lt $parts.Count; $i++) {
                Set-Step ('Step 1 of 2 - downloading part {0} of {1}' -f ($i + 1), $parts.Count) 'The blue bar moves as the bytes arrive; the line under it says how fast and how long is left.'
                Pump
                [void](Get-Part $i)
            }
            for ($i = 0; $i -lt $parts.Count; $i++) {
                $zipPath = Join-Path $cache ($parts[$i] + '.ok')
                $zipFile = Join-Path $cache $parts[$i]
                Set-Step ('Step 1 of 2 - unpacking part {0} of {1}' -f ($i + 1), $parts.Count) 'Copying the game files into the "game" folder beside the program.'
                Pump
                Expand-Part $zipFile $game 0.45 0.10
            }
            if (-not (Test-GameFiles $game)) {
                throw "After unpacking, $game does not hold exefs and romfs. Delete the folder and press Set it up again."
            }
            Set-Step 'Step 1 of 2 - tidying up' 'Removing the three download files now that the game files are in place (they can be fetched again if ever needed).'
            Pump
            foreach ($p in $parts) {
                Remove-Item -LiteralPath (Join-Path $cache $p) -Force -ErrorAction SilentlyContinue
                Remove-Item -LiteralPath (Join-Path $cache ($p + '.ok')) -Force -ErrorAction SilentlyContinue
            }
            Write-Memo 'game' $game
            $goodLabel.Text = 'Game files ready.'
        } else {
            $goodLabel.Text = 'Game files ready.'
            Write-Memo 'game' $game
        }

        # 2 - the game code
        if (-not (Test-Built)) {
            Start-Build
            while ($true) {
                $r = Step-Build
                if ($r -eq $true) { break }
                if ($r -eq $false) {
                    $badLabel.Text = "The build stopped: $($script:lastError)`nPress Set it up to try again - it carries on from where it was."
                    $setupBtn.Enabled = $true
                    return
                }
                Start-Sleep -Milliseconds 400
                Pump
            }
            $goodLabel.Text = 'Game code built.'
        } else {
            $goodLabel.Text = 'Game code ready.'
        }
        Write-Memo 'data' $data
        Set-Step 'Ready' 'Everything is set up. Press Play - next time, Play.bat opens straight to this window with Play ready.'
        Set-Progress 1 'done'
        $playBtn.Enabled = $true
        $setupBtn.Text = 'Set up again'
        $setupBtn.Enabled = $true
    } catch {
        $msg = $_.Exception.Message
        Log "failed: $msg"
        $badLabel.Text = "Something went wrong: $msg`nPress Set it up to try again; every step already done is kept."
        $setupBtn.Enabled = $true
    }
}

function Start-Game {
    if (-not (Test-Built)) { return }
    $argv = @('--play', '--data-dir', ('"' + $data + '"'), '--game-files', ('"' + $game + '"'), '--no-update-check')
    Log ("play: " + ($argv -join ' '))
    try { Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $here | Out-Null }
    catch { $badLabel.Text = "The program would not start: $($_.Exception.Message)" }
}

$setupBtn.Add_Click({ Invoke-Setup })
$playBtn.Add_Click({ Start-Game })
$folderBtn.Add_Click({ Start-Process explorer.exe $here })

# What the window says when it opens: where things stand right now.
if ((Test-GameFiles $game) -and (Test-Built)) {
    Set-Step 'Ready' 'Everything is set up. Press Play.'
    Set-Progress 1 'done'
    $goodLabel.Text = 'Game files ready.  Game code ready.'
    $playBtn.Enabled = $true
    $setupBtn.Text = 'Set up again'
} elseif (Test-GameFiles $game) {
    Set-Step 'Game files ready - one more step' 'Press Set it up: the game code still has to be built (10 to 30 minutes, once).'
    Set-Progress 0.5 'game files ready'
    $goodLabel.Text = 'Game files ready.'
    $setupBtn.Text = 'Build the game code'
} else {
    Set-Step 'Press "Set it up" to start' 'It downloads the game files, unpacks them and builds the game code - no questions asked.'
    Set-Progress 0 ''
    $setupBtn.Text = 'Set it up'
}

if ($NoWindow) { Invoke-Setup; exit 0 }
[void]$form.ShowDialog()
