Add-Type -AssemblyName System.Drawing

$size = 256
$bmp = New-Object System.Drawing.Bitmap $size, $size
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.Clear([System.Drawing.Color]::FromArgb(30, 30, 46))

$blue = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(137, 180, 250))
$dark = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(30, 30, 46))

$g.FillRectangle($blue, 56, 72, 144, 152)
$g.FillRectangle($blue, 88, 48, 80, 36)
$g.FillRectangle($dark, 80, 108, 96, 12)
$g.FillRectangle($dark, 80, 136, 72, 12)
$g.FillRectangle($dark, 80, 164, 56, 12)

$g.Dispose()

$hIcon = $bmp.GetHicon()
$icon = [System.Drawing.Icon]::FromHandle($hIcon)
$out = Join-Path $PSScriptRoot "PinClipboard.ico"
$fs = [System.IO.File]::OpenWrite($out)
$icon.Save($fs)
$fs.Close()
$bmp.Dispose()

Write-Output "Created $out"
