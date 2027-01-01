<#
  Kirby's Return to Dream Land Deluxe on PC - the one-window launcher and setup.

  Double-click Setup.bat (or Play.bat). The PLAY page does the whole job by itself:

    1. downloads the game files from the kirby-dump release (three zips, ~5.35 GB), resuming a part
       that was cut off;
    2. unpacks them into <this folder>\game (exefs + romfs);
    3. runs lasrecomp.exe --prepare, which builds the game code from those files (once, 10-30 min);
    4. the Play button starts the game.

  The CONTROLS page lists the keyboard keys and shows the official controller renders.

  Every step shows a progress bar, the numbers behind it and about how many minutes are left.
  The choice of folders is kept in %LOCALAPPDATA%\KirbyPC\setup.ini, so the next start opens ready
  to play. Nothing is hidden: setup-log.txt beside the exe has every line, larecomp.log the game's.

  -SelfTest [-Shot <png>] [-Page play|controls] opens the window, saves a picture of it and writes
  what it shows beside it (CI's launcher check uses this), then closes without starting a setup.
#>
param([switch]$NoWindow, [switch]$SelfTest, [string]$Shot = '', [string]$Page = 'play')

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

# ---------------------------------------------------------------- official art

# Nintendo's own Kirby's Return to Dream Land Deluxe logo, key art banner, cover and Kirby art,
# plus the official Xbox, PlayStation and Switch controller renders, sit in assets\ beside this
# script. A missing or unreadable file just leaves that one picture out, so the window still
# opens from a copy without the assets folder.
$artDir = Join-Path $PSScriptRoot 'assets'
$script:art = @{}
$artNames = @('kirby-logo.png', 'kirby-banner.png', 'kirby-cover.jpg', 'kirby-art.png', 'kirby-icon.png',
    'pad-xbox.png', 'pad-playstation.png', 'pad-switch.png')

function Load-Art {
    foreach ($name in $artNames) {
        $img = $null
        $path = Join-Path $artDir $name
        if (Test-Path -LiteralPath $path) {
            try { $img = [System.Drawing.Image]::FromFile($path) } catch { $img = $null }
        }
        $script:art[$name] = $img
    }
}
function Get-Art([string]$name) {
    if ($script:art.ContainsKey($name)) { return $script:art[$name] }
    return $null
}
# The box an image fills inside a frame without stretching it, or $null when the art is missing.
function Get-ArtFit([string]$name, [int]$x, [int]$y, [int]$w, [int]$h) {
    $img = Get-Art $name
    if (-not $img -or $img.Width -le 0 -or $img.Height -le 0) { return $null }
    $scale = [Math]::Min($w / $img.Width, $h / $img.Height)
    $dw = [int]($img.Width * $scale)
    $dh = [int]($img.Height * $scale)
    if ($dw -lt 1 -or $dh -lt 1) { return $null }
    return @{
        Image = $img
        X = $x + [int](($w - $dw) / 2)
        Y = $y + [int](($h - $dh) / 2)
        W = $dw
        H = $dh
    }
}
function Draw-Art($g, [string]$name, [int]$x, [int]$y, [int]$w, [int]$h) {
    $fit = Get-ArtFit $name $x $y $w $h
    if (-not $fit) { return $false }
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $rect = New-Object System.Drawing.Rectangle $fit.X, $fit.Y, $fit.W, $fit.H
    $g.DrawImage($fit.Image, $rect)
    return $true
}
function Draw-ArtRounded($g, [string]$name, [int]$x, [int]$y, [int]$w, [int]$h, [int]$radius) {
    $fit = Get-ArtFit $name $x $y $w $h
    if (-not $fit) { return $false }
    $gp = New-RoundPath ([single]$fit.X) ([single]$fit.Y) ([single]$fit.W) ([single]$fit.H) ([single]$radius)
    $state = $g.Save()
    $g.SetClip($gp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $rect = New-Object System.Drawing.Rectangle $fit.X, $fit.Y, $fit.W, $fit.H
    $g.DrawImage($fit.Image, $rect)
    $g.Restore($state)
    $gp.Dispose()
    return $true
}

# ---------------------------------------------------------------- colours and small drawing helpers

$ink = [System.Drawing.Color]::FromArgb(13, 17, 48)
$railColor = [System.Drawing.Color]::FromArgb(10, 13, 38)
$panelColor = [System.Drawing.Color]::FromArgb(22, 28, 72)
$raised = [System.Drawing.Color]::FromArgb(33, 42, 96)
$raisedHot = [System.Drawing.Color]::FromArgb(48, 60, 126)
$lineColor = [System.Drawing.Color]::FromArgb(58, 72, 140)
$textColor = [System.Drawing.Color]::FromArgb(245, 247, 255)
$muted = [System.Drawing.Color]::FromArgb(165, 178, 224)
$soft = [System.Drawing.Color]::FromArgb(205, 214, 246)
$pink = [System.Drawing.Color]::FromArgb(240, 62, 142)
$pinkHot = [System.Drawing.Color]::FromArgb(255, 96, 166)
$gold = [System.Drawing.Color]::FromArgb(255, 201, 64)
$goldHot = [System.Drawing.Color]::FromArgb(255, 219, 110)
$green = [System.Drawing.Color]::FromArgb(104, 232, 164)
$badColor = [System.Drawing.Color]::FromArgb(255, 170, 170)
$chipColor = [System.Drawing.Color]::FromArgb(46, 58, 122)

function New-Font([double]$size, [bool]$bold = $false) {
    $style = [System.Drawing.FontStyle]::Regular
    if ($bold) { $style = [System.Drawing.FontStyle]::Bold }
    return New-Object System.Drawing.Font -ArgumentList 'Segoe UI', $size, $style
}

function New-RoundPath([single]$x, [single]$y, [single]$w, [single]$h, [single]$r) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    if ($r -le 0 -or $w -le 1 -or $h -le 1) {
        $path.AddRectangle((New-Object System.Drawing.RectangleF -ArgumentList $x, $y, $w, $h))
        return $path
    }
    $d = [single]($r * 2)
    if ($d -gt $w) { $d = $w }
    if ($d -gt $h) { $d = $h }
    $path.AddArc($x, $y, $d, $d, 180, 90)
    $path.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $path.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $path.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function Set-Round($ctrl, [int]$radius) {
    $gp = New-RoundPath ([single]0) ([single]0) ([single]$ctrl.Width) ([single]$ctrl.Height) ([single]$radius)
    $ctrl.Region = New-Object System.Drawing.Region -ArgumentList $gp
    $gp.Dispose()
}

function New-Label($parent, [int]$x, [int]$y, [string]$text, [double]$size = 10, [bool]$bold = $false, $color = $null) {
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = $text
    $lbl.AutoSize = $true
    $lbl.Location = New-Object System.Drawing.Point $x, $y
    $lbl.Font = New-Font $size $bold
    $lbl.BackColor = $parent.BackColor
    if ($color) { $lbl.ForeColor = $color } else { $lbl.ForeColor = $textColor }
    $parent.Controls.Add($lbl)
    return $lbl
}

function New-Card($parent, [int]$x, [int]$y, [int]$w, [int]$h, [string]$title = '', [string]$sub = '') {
    $card = New-Object System.Windows.Forms.Panel
    $card.Location = New-Object System.Drawing.Point $x, $y
    $card.Size = New-Object System.Drawing.Size $w, $h
    $card.BackColor = $panelColor
    Set-Round $card 16
    $card.Add_Paint({
        param($s, $e)
        $g = $e.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $gp = New-RoundPath ([single]0.5) ([single]0.5) ([single]($s.Width - 1.5)) ([single]($s.Height - 1.5)) ([single]16)
        $pen = New-Object System.Drawing.Pen $lineColor, 1
        $g.DrawPath($pen, $gp)
        $pen.Dispose()
        $gp.Dispose()
    })
    $parent.Controls.Add($card)
    if ($title) { [void](New-Label $card 16 12 $title 11 $true $textColor) }
    if ($sub) { [void](New-Label $card 16 36 $sub 8.5 $false $muted) }
    return $card
}

function New-FlatButton($parent, [int]$x, [int]$y, [int]$w, [int]$h, [string]$text, [string]$style = 'ghost') {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text
    $b.FlatStyle = 'Flat'
    $b.FlatAppearance.BorderSize = 0
    $b.Cursor = [System.Windows.Forms.Cursors]::Hand
    $b.Font = New-Font 10 $true
    $b.Location = New-Object System.Drawing.Point $x, $y
    $b.Size = New-Object System.Drawing.Size $w, $h
    if ($style -eq 'play') {
        $b.BackColor = $pink
        $b.ForeColor = [System.Drawing.Color]::White
    } elseif ($style -eq 'gold') {
        $b.BackColor = $gold
        $b.ForeColor = $ink
    } else {
        $b.BackColor = $raised
        $b.ForeColor = $textColor
    }
    Set-Round $b 12
    $b.Tag = @{ Base = $b.BackColor; Style = $style }
    $b.Add_MouseEnter({
        if ($this.Tag.Style -eq 'play') { $this.BackColor = $pinkHot }
        elseif ($this.Tag.Style -eq 'gold') { $this.BackColor = $goldHot }
        else { $this.BackColor = $raisedHot }
    })
    $b.Add_MouseLeave({ $this.BackColor = $this.Tag.Base })
    $parent.Controls.Add($b)
    return $b
}

# A framed picture panel: the cover art in the side rail.
function New-ArtPanel($parent, [int]$x, [int]$y, [int]$w, [int]$h, [string]$name, [int]$radius = 10) {
    $p = New-Object System.Windows.Forms.Panel
    $p.Location = New-Object System.Drawing.Point $x, $y
    $p.Size = New-Object System.Drawing.Size $w, $h
    $p.BackColor = $parent.BackColor
    $p.Tag = @{ Name = $name; Radius = $radius }
    $p.Add_Paint({
        param($s, $e)
        $g = $e.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        if (Draw-ArtRounded $g ([string]$s.Tag.Name) 0 0 $s.Width $s.Height ([int]$s.Tag.Radius)) {
            $edge = New-RoundPath ([single]0.5) ([single]0.5) ([single]($s.Width - 1.5)) ([single]($s.Height - 1.5)) ([single]$s.Tag.Radius)
            $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(80, 255, 255, 255)), 1
            $g.DrawPath($pen, $edge)
            $pen.Dispose()
            $edge.Dispose()
        }
    })
    $parent.Controls.Add($p)
    return $p
}

# An official controller on a light product tile, with its family name underneath.
function New-OfficialPadTile($parent, [int]$x, [int]$y, [int]$w, [string]$name, [string]$caption) {
    $p = New-Object System.Windows.Forms.Panel
    $p.Location = New-Object System.Drawing.Point $x, $y
    $p.Size = New-Object System.Drawing.Size $w, 72
    $p.BackColor = $parent.BackColor
    $p.Tag = @{ Name = $name; Caption = $caption }
    $p.Add_Paint({
        param($s, $e)
        $g = $e.Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $gp = New-RoundPath 0 0 ([single]$s.Width) ([single]54) 10
        $light = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(238, 241, 247))
        $g.FillPath($light, $gp)
        $light.Dispose()
        $state = $g.Save()
        $g.SetClip($gp)
        $null = Draw-Art $g ([string]$s.Tag.Name) 4 3 ([int]($s.Width - 8)) 48
        $g.Restore($state)
        $gp.Dispose()
        $f = New-Font 7.5 $true
        $sf = New-Object System.Drawing.StringFormat
        $sf.Alignment = 'Center'
        $sf.LineAlignment = 'Center'
        $br = New-Object System.Drawing.SolidBrush $muted
        $g.DrawString([string]$s.Tag.Caption, $f, $br, (New-Object System.Drawing.RectangleF 0, 56, $s.Width, 15), $sf)
        $br.Dispose()
        $sf.Dispose()
        $f.Dispose()
    })
    $parent.Controls.Add($p)
    return $p
}

Load-Art

# ---------------------------------------------------------------- the window

$form = New-Object System.Windows.Forms.Form
$form.Text = "Kirby's Return to Dream Land Deluxe"
$form.ClientSize = New-Object System.Drawing.Size(900, 560)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox = $false
$form.BackColor = $ink
$form.Font = New-Font 10
$form.KeyPreview = $true
# The game's own Kirby icon as the window and taskbar icon when the art came with us.
try {
    $iconArt = Get-Art 'kirby-icon.png'
    if ($iconArt) { $form.Icon = [System.Drawing.Icon]::FromHandle($iconArt.GetHicon()) }
} catch {}

# ----- side rail
$sidebar = New-Object System.Windows.Forms.Panel
$sidebar.Dock = 'Left'
$sidebar.Width = 170
$sidebar.BackColor = $railColor
$sidebar.Add_Paint({
    param($s, $e)
    $g = $e.Graphics
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    # A few star dots, like the game's own starry sky.
    $stars = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(70, 190, 210, 255))
    $spots = @(@(12, 250), @(152, 274), @(28, 452), @(140, 476), @(96, 20), @(156, 62), @(20, 102), @(148, 146))
    foreach ($sp in $spots) { $g.FillEllipse($stars, [int]$sp[0], [int]$sp[1], 3, 3) }
    $stars.Dispose()
    $brush = New-Object System.Drawing.SolidBrush $pink
    $gp = New-RoundPath 18 18 44 44 13
    $g.FillPath($brush, $gp)
    $brush.Dispose()
    $gp.Dispose()
    if (-not (Draw-Art $g 'kirby-icon.png' 21 20 38 40)) {
        $f = New-Font 15 $true
        $sf = New-Object System.Drawing.StringFormat
        $sf.Alignment = 'Center'
        $sf.LineAlignment = 'Center'
        $tf = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::White)
        $g.DrawString('K', $f, $tf, (New-Object System.Drawing.RectangleF 18, 18, 44, 44), $sf)
        $tf.Dispose()
        $sf.Dispose()
        $f.Dispose()
    }
    $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(36, 44, 100)), 1
    $g.DrawLine($pen, 20, 494, 150, 494)
    $pen.Dispose()
})
$form.Controls.Add($sidebar)
[void](New-Label $sidebar 68 24 'KIRBY RTDL' 9.5 $true $textColor)
[void](New-Label $sidebar 68 42 'Deluxe PC port' 7.5 $false $muted)

$script:navButtons = @{}
$navItems = @(
    @{ Key = 'play'; Label = 'PLAY' },
    @{ Key = 'controls'; Label = 'CONTROLS' }
)
$navY = 88
foreach ($item in $navItems) {
    $nb = New-Object System.Windows.Forms.Button
    $nb.Text = $item.Label
    $nb.Tag = $item.Key
    $nb.TextAlign = 'MiddleLeft'
    $nb.FlatStyle = 'Flat'
    $nb.FlatAppearance.BorderSize = 0
    $nb.Font = New-Font 10 $true
    $nb.Cursor = [System.Windows.Forms.Cursors]::Hand
    $nb.Location = New-Object System.Drawing.Point 14, $navY
    $nb.Size = New-Object System.Drawing.Size 142, 44
    $nb.BackColor = $sidebar.BackColor
    $nb.ForeColor = $muted
    $nb.Padding = New-Object System.Windows.Forms.Padding -ArgumentList 14, 0, 0, 0
    $nb.Add_Click({ Show-Page ([string]$this.Tag) })
    $sidebar.Controls.Add($nb)
    $script:navButtons[$item.Key] = $nb
    $navY += 50
}
# Nintendo's own cover art in the rail.
[void](New-ArtPanel $sidebar 16 200 138 224 'kirby-cover.jpg' 12)
[void](New-Label $sidebar 20 508 'No game data inside.' 8 $false ([System.Drawing.Color]::FromArgb(130, 146, 208)))
[void](New-Label $sidebar 20 524 'Native PC port' 8 $true ([System.Drawing.Color]::FromArgb(130, 146, 208)))

# ----- pages container
$pages = New-Object System.Windows.Forms.Panel
$pages.Location = New-Object System.Drawing.Point 178, 10
$pages.Size = New-Object System.Drawing.Size 712, 540
$pages.BackColor = $ink
$form.Controls.Add($pages)

$pagePanels = @{}
foreach ($name in @('play', 'controls')) {
    $p = New-Object System.Windows.Forms.Panel
    $p.Location = New-Object System.Drawing.Point 0, 0
    $p.Size = New-Object System.Drawing.Size 712, 540
    $p.BackColor = $ink
    $p.Visible = $false
    $pages.Controls.Add($p)
    $pagePanels[$name] = $p
}

# ================================================================== PLAY page
$playPage = $pagePanels['play']

$hero = New-Object System.Windows.Forms.Panel
$hero.Location = New-Object System.Drawing.Point 0, 0
$hero.Size = New-Object System.Drawing.Size 712, 168
$hero.BackColor = $panelColor
$hero.Add_Paint({
    param($s, $e)
    $g = $e.Graphics
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $rect = New-Object System.Drawing.Rectangle 0, 0, $s.Width, $s.Height
    $brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, ([System.Drawing.Color]::FromArgb(42, 54, 140)), ([System.Drawing.Color]::FromArgb(16, 20, 62)), 14
    $gp = New-RoundPath 0 0 ([single]$s.Width) ([single]$s.Height) 18
    $g.FillPath($brush, $gp)
    $brush.Dispose()
    $ring = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(34, 255, 201, 64)), 20
    $g.DrawEllipse($ring, ($s.Width - 340), -250, 600, 600)
    $ring.Dispose()
    # The official key art banner on the right, the official logo on the left.
    $banner = Get-ArtFit 'kirby-banner.png' 468 10 234 148
    if ($banner) {
        $null = Draw-ArtRounded $g 'kirby-banner.png' 468 10 234 148 12
        $edge = New-RoundPath ([single]($banner.X + 0.5)) ([single]($banner.Y + 0.5)) ([single]($banner.W - 1)) ([single]($banner.H - 1)) 12
        $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(90, 255, 255, 255)), 1
        $g.DrawPath($pen, $edge)
        $pen.Dispose()
        $edge.Dispose()
    }
    $fName = New-Font 12 $true
    $fTag = New-Font 8.5 $true
    $fSub = New-Font 8.5
    $white = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::White)
    $goldBrush = New-Object System.Drawing.SolidBrush $gold
    $softBrush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(210, 220, 255))
    if (Draw-Art $g 'kirby-logo.png' 18 8 238 152) {
        $g.DrawString('Native PC port', $fName, $white, 276, 44)
        $g.DrawString('Windows - Vulkan - 60 fps', $fTag, $goldBrush, 276, 72)
        $g.DrawString("Built from your own game files.`nNo game data inside.", $fSub, $softBrush, 276, 96)
    } else {
        $g.DrawString("Kirby's Return to Dream Land", $fName, $white, 24, 40)
        $g.DrawString('Deluxe - native PC port', $fTag, $goldBrush, 26, 70)
    }
    $white.Dispose()
    $goldBrush.Dispose()
    $softBrush.Dispose()
    $fName.Dispose()
    $fTag.Dispose()
    $fSub.Dispose()
})
$playPage.Controls.Add($hero)

$setupCard = New-Card $playPage 0 178 712 240 'Setup' 'The whole setup runs in this window - about 20 minutes on a fast connection.'

$stepLabel = New-Label $setupCard 18 60 'Checking your PC...' 11.5 $true $gold
$detailLabel = New-Object System.Windows.Forms.Label
$detailLabel.Text = ''
$detailLabel.ForeColor = $soft
$detailLabel.BackColor = $panelColor
$detailLabel.Font = New-Font 8.5
$detailLabel.Location = New-Object System.Drawing.Point 18, 88
$detailLabel.Size = New-Object System.Drawing.Size 676, 36
$setupCard.Controls.Add($detailLabel)

$script:barFrac = 0.0
$bar = New-Object System.Windows.Forms.Panel
$bar.Location = New-Object System.Drawing.Point 18, 128
$bar.Size = New-Object System.Drawing.Size 676, 18
$bar.BackColor = $panelColor
$bar.Add_Paint({
    param($s, $e)
    $g = $e.Graphics
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $track = New-RoundPath 0 0 ([single]$s.Width) ([single]$s.Height) 9
    $bg = New-Object System.Drawing.SolidBrush $raised
    $g.FillPath($bg, $track)
    $bg.Dispose()
    $frac = [double]$script:barFrac
    if ($frac -gt 0.001) {
        $w = [single]([Math]::Max(18, $s.Width * $frac))
        $fill = New-RoundPath 0 0 $w ([single]$s.Height) 9
        $rect = New-Object System.Drawing.Rectangle 0, 0, ([int]$w), $s.Height
        $grad = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, $pink, $gold, 0
        $g.FillPath($grad, $fill)
        $grad.Dispose()
        $fill.Dispose()
    }
    $track.Dispose()
})
$setupCard.Controls.Add($bar)

$timeLabel = New-Label $setupCard 18 152 '' 8.5 $false $muted
$goodLabel = New-Label $setupCard 18 174 '' 9.5 $true $green
$badLabel = New-Object System.Windows.Forms.Label
$badLabel.Text = ''
$badLabel.ForeColor = $badColor
$badLabel.BackColor = $panelColor
$badLabel.Font = New-Font 8.5
$badLabel.Location = New-Object System.Drawing.Point 18, 196
$badLabel.Size = New-Object System.Drawing.Size 676, 36
$setupCard.Controls.Add($badLabel)

$playBtn = New-FlatButton $playPage 0 428 280 58 'Play' 'play'
$playBtn.Font = New-Font 13 $true
$playBtn.Enabled = $false
$setupBtn = New-FlatButton $playPage 290 432 140 50 'Set it up' 'gold'
$folderBtn = New-FlatButton $playPage 440 432 130 50 'Open folder' 'ghost'
$closeBtn = New-FlatButton $playPage 582 432 130 50 'Close' 'ghost'
[void](New-Label $playPage 2 498 'Enter - play    F1 in game - settings    Esc - close this window' 8.5 $false $muted)

# ================================================================== CONTROLS page
$ctlPage = $pagePanels['controls']
[void](New-Label $ctlPage 0 2 'Controls' 20 $true $textColor)
[void](New-Label $ctlPage 0 38 'Every input has a keyboard key and a controller button - F1 in the game opens the settings to change any of them.' 9 $false $muted)

$keyRows = @(
    @{ In = 'A'; Key = 'K' },
    @{ In = 'B'; Key = 'J' },
    @{ In = 'X'; Key = 'L' },
    @{ In = 'Y'; Key = 'I' },
    @{ In = 'L / R'; Key = 'Q / E' },
    @{ In = 'ZL / ZR'; Key = '1 / 3' },
    @{ In = '+ / -'; Key = 'Enter / Backspace' },
    @{ In = 'Left stick'; Key = 'W A S D' },
    @{ In = 'D-pad'; Key = 'Arrow keys' },
    @{ In = 'Stick clicks'; Key = 'F / Numpad 0' },
    @{ In = 'Right stick'; Key = 'Numpad 8 / 4 / 5 / 6' }
)

$keysCard = New-Card $ctlPage 0 70 340 466 'Keyboard' 'Defaults - all of them change in game'
$rowY = 66
foreach ($row in $keyRows) {
    $rp = New-Object System.Windows.Forms.Panel
    $rp.Location = New-Object System.Drawing.Point 14, $rowY
    $rp.Size = New-Object System.Drawing.Size 312, 28
    $rp.BackColor = $raised
    Set-Round $rp 8
    $keysCard.Controls.Add($rp)
    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = $row.In
    $lbl.AutoSize = $true
    $lbl.Font = New-Font 9 $true
    $lbl.ForeColor = $textColor
    $lbl.BackColor = $raised
    $lbl.Location = New-Object System.Drawing.Point 10, 4
    $rp.Controls.Add($lbl)
    $cap = New-Object System.Windows.Forms.Label
    $cap.Text = $row.Key
    $cap.AutoSize = $false
    $cap.Size = New-Object System.Drawing.Size 186, 22
    $cap.Font = New-Font 8.5 $true
    $cap.ForeColor = $textColor
    $cap.BackColor = $chipColor
    $cap.TextAlign = 'MiddleRight'
    $cap.Location = New-Object System.Drawing.Point 118, 3
    Set-Round $cap 7
    $rp.Controls.Add($cap)
    $rowY += 31
}
$keyNote = New-Label $keysCard 16 412 'In game: F1 or Esc opens the menu, F11 switches full screen, F9 takes a frame dump.' 8.5 $false $muted
$keyNote.MaximumSize = New-Object System.Drawing.Size 308, 0

$padCard = New-Card $ctlPage 352 70 360 466 'Controllers' 'Xbox, PlayStation and Switch pads all work by position.'
[void](New-OfficialPadTile $padCard 16 64 100 'pad-xbox.png' 'Xbox')
[void](New-OfficialPadTile $padCard 124 64 100 'pad-playstation.png' 'PlayStation')
[void](New-OfficialPadTile $padCard 232 64 100 'pad-switch.png' 'Switch')
$padNotes = @(
    'Switch layout: A (east) = A, B (south) = B, X (north) = X, Y (west) = Y.',
    'Xbox / PlayStation pads: turn on Confirm button (F1 - Controls) so A sits on the pad''s bottom button.',
    'L / R shoulders, ZL / ZR triggers, + / - Start / Back, L3 / R3 stick clicks.',
    'The menu opens with Home, or Back + Start together.',
    'Remap: F1 in game, or larecomp.ini next to the exe (bind_key_ / bind_pad_).'
) -join [Environment]::NewLine
$padText = New-Label $padCard 16 150 $padNotes 8.5 $false $soft
$padText.MaximumSize = New-Object System.Drawing.Size 328, 0

$artPanel = New-Object System.Windows.Forms.Panel
$artPanel.Location = New-Object System.Drawing.Point 16, 300
$artPanel.Size = New-Object System.Drawing.Size 328, 152
$artPanel.BackColor = $panelColor
$artPanel.Add_Paint({
    param($s, $e)
    $g = $e.Graphics
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $null = Draw-Art $g 'kirby-art.png' 0 0 $s.Width $s.Height
})
$padCard.Controls.Add($artPanel)

# ---------------------------------------------------------------- pages and live state

function Show-Page([string]$name) {
    if (-not $pagePanels.ContainsKey($name)) { $name = 'play' }
    foreach ($k in $pagePanels.Keys) { $pagePanels[$k].Visible = ($k -eq $name) }
    foreach ($k in $script:navButtons.Keys) {
        $b = $script:navButtons[$k]
        if ($k -eq $name) {
            $b.BackColor = $raised
            $b.ForeColor = [System.Drawing.Color]::White
        } else {
            $b.BackColor = $sidebar.BackColor
            $b.ForeColor = $muted
        }
    }
}

function Set-Step([string]$step, [string]$detail) {
    $stepLabel.Text = $step
    if ($null -ne $detail) { $detailLabel.Text = $detail }
    $form.Refresh()
}
function Set-Progress([double]$frac, [string]$left) {
    if ($frac -lt 0) { $frac = 0 }
    if ($frac -gt 1) { $frac = 1 }
    $script:barFrac = $frac
    $bar.Invalidate()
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
                Set-Step ('Step 1 of 2 - downloading part {0} of {1}' -f ($i + 1), $parts.Count) 'The bar moves as the bytes arrive; the line under it says how fast and how long is left.'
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
$closeBtn.Add_Click({ $form.Close() })
$form.CancelButton = $closeBtn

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

Show-Page 'play'
if ($SelfTest -and $Page -eq 'controls') { Show-Page 'controls' }

# The selftest: save what the window really shows, write the numbers beside it, close without
# running a setup (CI's launcher check uses this).
$script:selfTestFailed = $false
$form.Add_Shown({
    if ($SelfTest) {
        try {
            $form.Refresh()
            $bmp = New-Object System.Drawing.Bitmap -ArgumentList $form.Width, $form.Height
            $form.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle -ArgumentList 0, 0, $form.Width, $form.Height))
            if ($Shot) { $bmp.Save($Shot, [System.Drawing.Imaging.ImageFormat]::Png) }
            $bmp.Dispose()
            $loaded = @($artNames | Where-Object { $script:art[$_] }).Count
            $summary = "selftest: ok page={0} size={1}x{2} art={3} keys={4} step={5}" -f $Page, $form.Width, $form.Height, $loaded, $keyRows.Count, $stepLabel.Text
            if ($Shot) { Set-Content -LiteralPath ($Shot + '.txt') -Value $summary -Encoding ASCII }
            Write-Output $summary
        } catch {
            $script:selfTestFailed = $true
            $failure = "selftest: fail " + $_.Exception.Message
            if ($Shot) { Set-Content -LiteralPath ($Shot + '.txt') -Value $failure -Encoding ASCII }
            Write-Output $failure
        }
        $form.Close()
    }
})

if ($NoWindow) { Invoke-Setup; exit 0 }
[void]$form.ShowDialog()
if ($SelfTest -and $script:selfTestFailed) { exit 1 }
