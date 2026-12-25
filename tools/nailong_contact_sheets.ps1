param([string]$ShotDirectory = '_shots/nailong_release')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$workspace = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$source = (Resolve-Path (Join-Path $workspace $ShotDirectory)).Path
$output = Join-Path $workspace '_shots/nailong_review'
[IO.Directory]::CreateDirectory($output) | Out-Null
$files = @(Get-ChildItem -LiteralPath $source -Filter '*.png' | Sort-Object Name)
$font = New-Object Drawing.Font('Microsoft YaHei', 11)
$brush = New-Object Drawing.SolidBrush([Drawing.Color]::White)
for ($page = 0; $page -lt [Math]::Ceiling($files.Count / 6.0); $page++) {
    $canvas = New-Object Drawing.Bitmap(1280, 1152)
    $graphics = [Drawing.Graphics]::FromImage($canvas)
    $graphics.Clear([Drawing.Color]::FromArgb(20, 18, 20))
    for ($slot = 0; $slot -lt 6; $slot++) {
        $index = $page * 6 + $slot
        if ($index -ge $files.Count) { break }
        $x = ($slot % 2) * 640
        $y = [Math]::Floor($slot / 2) * 384
        $image = [Drawing.Image]::FromFile($files[$index].FullName)
        $graphics.DrawImage($image, [int]$x, [int]$y, 640, 360)
        $graphics.DrawString($files[$index].Name, $font, $brush, [float]($x + 6), [float]($y + 362))
        $image.Dispose()
    }
    $destination = Join-Path $output ('sheet_{0:D2}.png' -f ($page + 1))
    $canvas.Save($destination, [Drawing.Imaging.ImageFormat]::Png)
    $graphics.Dispose()
    $canvas.Dispose()
    Write-Output $destination
}
$brush.Dispose()
$font.Dispose()
