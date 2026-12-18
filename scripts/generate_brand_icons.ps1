$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent $PSScriptRoot
$sourcePath = Join-Path $root "assets/images/halmex_mark.png"
if (-not (Test-Path $sourcePath)) {
  throw "Asset nao encontrado: assets/images/halmex_mark.png"
}

$source = [System.Drawing.Image]::FromFile($sourcePath)
$background = [System.Drawing.Color]::FromArgb(255, 0, 8, 11)
$transparent = [System.Drawing.Color]::Transparent
$png = [System.Drawing.Imaging.ImageFormat]::Png

function Save-BrandImage {
  param(
    [string]$Path,
    [int]$Size,
    [double]$Scale = 1.0,
    [System.Drawing.Color]$Background = $transparent,
    [switch]$Opaque
  )
  $format = [System.Drawing.Imaging.PixelFormat]::Format32bppArgb
  if ($Opaque) { $format = [System.Drawing.Imaging.PixelFormat]::Format24bppRgb }
  $bitmap = New-Object System.Drawing.Bitmap $Size, $Size, $format
  $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
  $graphics.Clear($Background)
  $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality

  $target = [int][math]::Round($Size * $Scale)
  $offset = [int][math]::Round(($Size - $target) / 2)
  $dest = New-Object System.Drawing.Rectangle $offset, $offset, $target, $target
  $src = New-Object System.Drawing.Rectangle 0, 0, $source.Width, $source.Height
  $graphics.DrawImage($source, $dest, $src, [System.Drawing.GraphicsUnit]::Pixel)
  $graphics.Dispose()

  $dir = Split-Path -Parent $Path
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
  $bitmap.Save($Path, $png)
  $bitmap.Dispose()
}

$androidRes = Join-Path $root "android/app/src/main/res"
$androidDensities = @{
  "mdpi"    = 48
  "hdpi"    = 72
  "xhdpi"   = 96
  "xxhdpi"  = 144
  "xxxhdpi" = 192
}
$androidForegroundSizes = @{
  "mdpi"    = 108
  "hdpi"    = 162
  "xhdpi"   = 216
  "xxhdpi"  = 324
  "xxxhdpi" = 432
}
foreach ($density in $androidDensities.Keys) {
  Save-BrandImage (Join-Path $androidRes "mipmap-$density/ic_launcher.png") $androidDensities[$density]
  Save-BrandImage (Join-Path $androidRes "mipmap-$density/ic_launcher_foreground.png") $androidForegroundSizes[$density]
}
Save-BrandImage (Join-Path $androidRes "drawable-nodpi/launch_image.png") 288

$iosIcons = @{
  "Icon-App-20x20@1x.png"        = 20
  "Icon-App-20x20@2x.png"        = 40
  "Icon-App-20x20@3x.png"        = 60
  "Icon-App-29x29@1x.png"        = 29
  "Icon-App-29x29@2x.png"        = 58
  "Icon-App-29x29@3x.png"        = 87
  "Icon-App-40x40@1x.png"        = 40
  "Icon-App-40x40@2x.png"        = 80
  "Icon-App-40x40@3x.png"        = 120
  "Icon-App-60x60@2x.png"        = 120
  "Icon-App-60x60@3x.png"        = 180
  "Icon-App-76x76@1x.png"        = 76
  "Icon-App-76x76@2x.png"        = 152
  "Icon-App-83.5x83.5@2x.png"    = 167
  "Icon-App-1024x1024@1x.png"    = 1024
}
$iosIconDir = Join-Path $root "ios/Runner/Assets.xcassets/AppIcon.appiconset"
foreach ($name in $iosIcons.Keys) {
  Save-BrandImage -Path (Join-Path $iosIconDir $name) -Size $iosIcons[$name] -Background $background -Opaque
}

$iosLaunchDir = Join-Path $root "ios/Runner/Assets.xcassets/LaunchImage.imageset"
Save-BrandImage (Join-Path $iosLaunchDir "LaunchImage.png") 120
Save-BrandImage (Join-Path $iosLaunchDir "LaunchImage@2x.png") 240
Save-BrandImage (Join-Path $iosLaunchDir "LaunchImage@3x.png") 360

$webIcons = Join-Path $root "web/icons"
Save-BrandImage (Join-Path $root "web/favicon.png") 64
Save-BrandImage (Join-Path $webIcons "Icon-192.png") 192
Save-BrandImage (Join-Path $webIcons "Icon-512.png") 512
Save-BrandImage (Join-Path $webIcons "Icon-maskable-192.png") 192 0.9 $background
Save-BrandImage (Join-Path $webIcons "Icon-maskable-512.png") 512 0.9 $background

$source.Dispose()
Write-Output "Icones da marca HALMEX gerados com sucesso."
