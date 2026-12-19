<#
Roguelike: builds the roguelike screens' bitmap fonts from the TTFs in
source/, into Fonts/Roguelike/. Run it again after changing a font or the
character list:

    powershell -ExecutionPolicy Bypass -File tools/fonts/make-fonts.ps1

Uses Windows' own font renderer (WPF), so it needs nothing installed.

Each font becomes one texture page plus an .ini in StepMania's format.
A page's "(res WxH)" is its size in theme units, so a page can be drawn
at a higher resolution than the units it covers:

  * Heading: Press Start 2P, a true 8x8 pixel font. One texel per font
    pixel, edges not smoothed; screens draw it with texture filtering
    off, so it scales up as hard pixels at any size.
  * Body: Pixelify Sans, Regular and SemiBold. Not on a strict pixel
    grid, so it's drawn smoothed. A 24-unit em, rendered at 1.125 texels
    per unit: drawn at the usual zoom of 0.5 that's 27 px, a 1080p
    screen's size for 12 units.

The converted fonts get new names: the OFL doesn't allow a modified
version (a bitmap conversion is one) to use a Reserved Font Name, and
"Press Start 2P" is one.
#>

param(
	[string]$Out = (Join-Path $PSScriptRoot "..\..\Fonts\Roguelike")
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName PresentationCore, WindowsBase

$Source = Join-Path $PSScriptRoot "source"

# Printable ASCII, Latin-1, and the punctuation the screens use; each font
# keeps only the characters it has.
$Chars = @()
$Chars += 32..126
$Chars += 160..255 | Where-Object { $_ -ne 173 }
$Chars += 0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2026, 0x2190, 0x2191, 0x2192, 0x2193

$Fonts = @(
	@{ File = "PressStart2P-Regular.ttf";  Name = "_roguelike heading";       Em = 8;  Scale = 1;     Aliased = $true;  Pad = 1; Mult = 1; Import = "" },
	@{ File = "PixelifySans-Regular.ttf";  Name = "_roguelike body";          Em = 24; Scale = 1.125; Aliased = $false; Pad = 2; Mult = 8; Import = "16px fonts/_16px fonts" },
	@{ File = "PixelifySans-SemiBold.ttf"; Name = "_roguelike semibold"; Em = 24; Scale = 1.125; Aliased = $false; Pad = 2; Mult = 8; Import = "16px fonts/_16px fonts" }
)

$Cols = 16

function RoundUp([double]$v, [int]$mult) {
	return [int]([math]::Ceiling($v / $mult) * $mult)
}

function Make-Font($spec) {
	$gt = New-Object System.Windows.Media.GlyphTypeface (New-Object System.Uri (Join-Path $Source $spec.File))
	$S = [double]$spec.Scale
	$em = [double]$spec.Em
	$emPx = $em * $S

	# glyphs, with their advances and outlines
	$glyphs = @()
	foreach ($code in $Chars) {
		$gi = 0
		if (-not $gt.CharacterToGlyphMap.TryGetValue($code, [ref]$gi)) { continue }
		$adv = [int][math]::Round($gt.AdvanceWidths[$gi] * $em)
		$geo = $gt.GetGlyphOutline($gi, $emPx, $emPx)
		$b = $geo.Bounds
		$glyphs += @{ Code = $code; Index = $gi; Adv = $adv; Geo = $geo; Bounds = $b; Empty = $b.IsEmpty }
	}

	# the cell: room for the widest glyph and its overhangs, and for every
	# glyph's top and bottom
	$minY = 0.0; $maxY = 0.0; $overhang = 0.0; $maxAdv = 0
	foreach ($g in $glyphs) {
		if ($g.Adv -gt $maxAdv) { $maxAdv = $g.Adv }
		if ($g.Empty) { continue }
		$b = $g.Bounds
		if ($b.Top / $S -lt $minY) { $minY = $b.Top / $S }
		if ($b.Bottom / $S -gt $maxY) { $maxY = $b.Bottom / $S }
		$left = [math]::Max(0, -$b.Left / $S)
		$right = [math]::Max(0, $b.Right / $S - $g.Adv)
		$overhang = [math]::Max($overhang, [math]::Max($left, $right))
	}
	$top = [math]::Floor($minY)
	$bottom = [math]::Ceiling($maxY)
	$cellW = RoundUp ($maxAdv + 2 * [math]::Ceiling($overhang) + 2 * $spec.Pad) $spec.Mult
	$cellH = RoundUp ($bottom - $top + 2 * $spec.Pad) $spec.Mult
	$baseline = $spec.Pad - $top

	# "Top" is where capitals start, which the engine uses to centre text
	$capTop = $baseline - 7
	$hGlyph = $glyphs | Where-Object { $_.Code -eq [int][char]'H' } | Select-Object -First 1
	if ($hGlyph) { $capTop = [int][math]::Round($baseline + $hGlyph.Bounds.Top / $S) }

	$rows = [int][math]::Ceiling($glyphs.Count / $Cols)
	$wPx = [int]($Cols * $cellW * $S)
	$hPx = [int]($rows * $cellH * $S)

	# draw each glyph centred on its advance in its cell: the engine draws
	# the middle of each cell, as wide as the advance plus the extra pixels
	$dv = New-Object System.Windows.Media.DrawingVisual
	if ($spec.Aliased) {
		[System.Windows.Media.RenderOptions]::SetEdgeMode($dv, [System.Windows.Media.EdgeMode]::Aliased)
	}
	$dc = $dv.RenderOpen()
	for ($i = 0; $i -lt $glyphs.Count; $i++) {
		$g = $glyphs[$i]
		if ($g.Empty) { continue }
		$col = $i % $Cols
		$row = [math]::Floor($i / $Cols)
		$x = ($col * $cellW + ($cellW - $g.Adv) / 2) * $S
		$y = ($row * $cellH + $baseline) * $S
		$dc.PushTransform((New-Object System.Windows.Media.TranslateTransform $x, $y))
		$dc.DrawGeometry([System.Windows.Media.Brushes]::White, $null, $g.Geo)
		$dc.Pop()
	}
	$dc.Close()

	$rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap $wPx, $hPx, 96, 96, ([System.Windows.Media.PixelFormats]::Pbgra32)
	$rtb.Render($dv)
	# straight alpha, so smoothed edges stay white rather than going grey
	$straight = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap $rtb, ([System.Windows.Media.PixelFormats]::Bgra32), $null, 0

	$res = if ($S -eq 1) { "" } else { " (res {0}x{1})" -f ($Cols * $cellW), ($rows * $cellH) }
	$png = Join-Path $Out ("{0} {1}x{2}{3}.png" -f $spec.Name, $Cols, $rows, $res)
	$enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
	$enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($straight))
	$fs = [System.IO.File]::Create($png)
	$enc.Save($fs)
	$fs.Close()

	# the .ini
	$extra = [int][math]::Ceiling($overhang) + $(if ($spec.Aliased) { 0 } else { 1 })
	$lines = New-Object System.Collections.Generic.List[string]
	$lines.Add("; Made by tools/fonts/make-fonts.ps1 from $($spec.File). See Licenses/.")
	$lines.Add("[common]")
	$lines.Add("Baseline=$baseline")
	$lines.Add("Top=$capTop")
	$lines.Add("LineSpacing=$([int][math]::Ceiling($gt.Height * $em))")
	$lines.Add("DrawExtraPixelsLeft=$extra")
	$lines.Add("DrawExtraPixelsRight=$extra")
	$lines.Add("AdvanceExtraPixels=0")
	if ($spec.Import) { $lines.Add("import=$($spec.Import)") }
	$lines.Add("")
	$lines.Add("[main]")
	for ($r = 0; $r -lt $rows; $r++) {
		$sb = New-Object System.Text.StringBuilder
		for ($c = 0; $c -lt $Cols; $c++) {
			$i = $r * $Cols + $c
			if ($i -ge $glyphs.Count) { break }
			[void]$sb.Append([char]::ConvertFromUtf32($glyphs[$i].Code))
		}
		$lines.Add(("Line {0}={1}" -f $r, $sb.ToString()))
	}
	$lines.Add("")
	for ($i = 0; $i -lt $glyphs.Count; $i++) { $lines.Add("$i=$($glyphs[$i].Adv)") }
	$ini = Join-Path $Out ("{0}.ini" -f $spec.Name)
	[System.IO.File]::WriteAllText($ini, ($lines -join "`r`n") + "`r`n", (New-Object System.Text.UTF8Encoding $false))

	"{0}: {1} glyphs, cell {2}x{3} units, page {4}x{5} px, baseline {6}, top {7}" -f $spec.Name, $glyphs.Count, $cellW, $cellH, $wPx, $hPx, $baseline, $capTop
}

New-Item -ItemType Directory -Force $Out | Out-Null
Get-ChildItem $Out -Filter "_roguelike*" | Remove-Item
foreach ($f in $Fonts) { Make-Font $f }

# licences go with the fonts
$lic = Join-Path $Out "Licenses"
New-Item -ItemType Directory -Force $lic | Out-Null
Copy-Item (Join-Path $Source "OFL-*.txt") $lic
