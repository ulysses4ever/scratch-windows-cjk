# Where do non-ASCII characters in a path get lost on the way to ghc-pkg?
# The strings are built from code points so that no file encoding matters.
$ErrorActionPreference = 'Continue'
$cjk = [string][char]0x6587 + [char]0x6863   # the two characters of -文档
$lat = [string][char]0x00E9                  # é
$base = $env:RUNNER_TEMP

$shim = (Get-Command ghc-pkg).Source
$libdir = (ghc --print-libdir).Trim()
$real = Get-ChildItem -Path (Join-Path (Split-Path (Split-Path $libdir)) 'bin') -Filter 'ghc-pkg*.exe' | Select-Object -First 1 -ExpandProperty FullName
Write-Host "ghc-pkg on PATH: $shim ($((Get-Item $shim).Length) bytes)"
Write-Host "ghc-pkg in GHC's bin: $real ($((Get-Item $real).Length) bytes)"

function Init($exe, $label, $arg, $check) {
  & $exe init $arg 2>&1 | ForEach-Object { Write-Host "    $_" }
  Write-Host ("  {0}: exit={1} created={2}" -f $label, $LASTEXITCODE, (Test-Path -LiteralPath $check))
}

function Probe($name, $suffix) {
  $dirName = "probe-$name-$suffix"
  $dir = Join-Path $base $dirName
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  Write-Host "=== $name ($dirName)"
  Write-Host "  getArgs of a fresh GHC program:"
  ./args.exe $suffix "$dir\x" | ForEach-Object { Write-Host "    $_" }
  foreach ($pair in @(@('PATH ghc-pkg', $shim), @('GHC bin ghc-pkg', $real))) {
    $label = $pair[0]; $exe = $pair[1]
    Init $exe "$label, absolute path" (Join-Path $dir "$($label -replace ' ','-')-abs.db") (Join-Path $dir "$($label -replace ' ','-')-abs.db")
    Push-Location $base
    Init $exe "$label, relative path with the characters" "$dirName\$($label -replace ' ','-')-rel.db" (Join-Path $dir "$($label -replace ' ','-')-rel.db")
    Pop-Location
    Push-Location $dir
    Init $exe "$label, relative path without them" "$($label -replace ' ','-')-inside.db" (Join-Path $dir "$($label -replace ' ','-')-inside.db")
    Pop-Location
  }
}

Probe 'latin1' $lat
Probe 'cjk' $cjk
