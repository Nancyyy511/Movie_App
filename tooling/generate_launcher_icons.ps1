param(
    [string]$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$sourcePath = Join-Path $ProjectRoot 'assets\launcher_icon\movie_app_icon_source.png'
if (-not (Test-Path -LiteralPath $sourcePath)) {
    throw "Launcher icon source not found: $sourcePath"
}

$source = [System.Drawing.Bitmap]::new($sourcePath)

function Write-IconPng {
    param(
        [Parameter(Mandatory)][int]$Size,
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][bool]$TransparentBackground,
        [double]$Scale = 1.0
    )

    $parent = Split-Path -Parent $Path
    [System.IO.Directory]::CreateDirectory($parent) | Out-Null
    $canvas = [System.Drawing.Bitmap]::new(
        $Size,
        $Size,
        [System.Drawing.Imaging.PixelFormat]::Format32bppArgb
    )
    $graphics = [System.Drawing.Graphics]::FromImage($canvas)
    try {
        $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        if ($TransparentBackground) {
            $graphics.Clear([System.Drawing.Color]::Transparent)
        } else {
            $graphics.Clear([System.Drawing.Color]::White)
        }

        $fit = [Math]::Min($Size / $source.Width, $Size / $source.Height) * $Scale
        $drawWidth = [single]($source.Width * $fit)
        $drawHeight = [single]($source.Height * $fit)
        $left = [single](($Size - $drawWidth) / 2)
        $top = [single](($Size - $drawHeight) / 2)
        $graphics.DrawImage($source, $left, $top, $drawWidth, $drawHeight)
        $canvas.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
    }
    finally {
        $graphics.Dispose()
        $canvas.Dispose()
    }
}

try {
    # Legacy Android launchers use a full square image with a white matte.
    $androidSizes = @{
        'mipmap-mdpi' = 48
        'mipmap-hdpi' = 72
        'mipmap-xhdpi' = 96
        'mipmap-xxhdpi' = 144
        'mipmap-xxxhdpi' = 192
    }
    foreach ($entry in $androidSizes.GetEnumerator()) {
        $path = Join-Path $ProjectRoot "android\app\src\main\res\$($entry.Key)\ic_launcher.png"
        Write-IconPng -Size $entry.Value -Path $path -TransparentBackground $false
    }

    # A 108dp adaptive icon has a 66dp central safe zone. Keep all artwork in it.
    $foregroundPath = Join-Path $ProjectRoot 'android\app\src\main\res\drawable-nodpi\ic_launcher_foreground.png'
    Write-IconPng -Size 432 -Path $foregroundPath -TransparentBackground $true -Scale (66.0 / 108.0)

    # Regenerate every image referenced by the existing iOS AppIcon catalog.
    $contentsPath = Join-Path $ProjectRoot 'ios\Runner\Assets.xcassets\AppIcon.appiconset\Contents.json'
    $catalog = Get-Content -LiteralPath $contentsPath -Raw | ConvertFrom-Json
    foreach ($entry in $catalog.images) {
        $sizeParts = $entry.size -split 'x'
        $points = [double]$sizeParts[0]
        $scale = [double]($entry.scale -replace 'x', '')
        $pixels = [int][Math]::Ceiling($points * $scale)
        $path = Join-Path (Split-Path -Parent $contentsPath) $entry.filename
        Write-IconPng -Size $pixels -Path $path -TransparentBackground $false
    }
}
finally {
    $source.Dispose()
}
