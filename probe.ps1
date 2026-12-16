# Where do non-ASCII characters in a path get lost on the way to ghc-pkg?
# The strings are built from code points so that no file encoding matters.
$ErrorActionPreference = 'Continue'
$cjk = [string][char]0x6587 + [char]0x6863   # the two characters of -文档
$lat = [string][char]0x00E9                  # é
$base = $env:RUNNER_TEMP

$shim = (Get-Command ghc-pkg).Source
$shimDir = Split-Path $shim
$ver = (ghc --numeric-version).Trim()
$ghcBin = (ghcup whereis --directory ghc $ver).Trim()
Write-Host "ghcup's bin ($shimDir):"
Get-ChildItem $shimDir -Filter 'ghc-pkg*' | ForEach-Object { Write-Host "  $($_.Name) $($_.Length) bytes" }
Get-ChildItem $shimDir -Filter '*.shim' | Select-Object -First 3 | ForEach-Object { Write-Host "  $($_.Name): $((Get-Content $_.FullName) -join ' | ')" }
Write-Host "GHC's bin ($ghcBin):"
Get-ChildItem $ghcBin -Filter 'ghc-pkg*' | ForEach-Object { Write-Host "  $($_.Name) $($_.Length) bytes" }
$real = Get-ChildItem $ghcBin -Filter 'ghc-pkg*.exe' | Sort-Object Length -Descending | Select-Object -First 1 -ExpandProperty FullName
Write-Host "real ghc-pkg: $real"

# The argument printer behind a copy of the same shim, if the shim is the
# scoop-style kind that reads <name>.shim next to it.
$argsShim = $null
if (Test-Path (Join-Path $shimDir 'ghc-pkg.shim')) {
  $argsShim = Join-Path $PWD 'args-shim.exe'
  Copy-Item $shim $argsShim
  Set-Content -Path (Join-Path $PWD 'args-shim.shim') -Value ("path = " + (Join-Path $PWD 'args.exe'))
}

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
  if ($argsShim) {
    Write-Host "  getArgs of the same program behind a copy of ghcup's shim:"
    & $argsShim $suffix "$dir\x" | ForEach-Object { Write-Host "    $_" }
  }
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

# Run 3: is it GHC's unversioned wrapper, and does ghc.exe do the same?
Write-Host "=== wrappers"
Get-ChildItem $shimDir -Filter 'ghc-pkg.shim' | ForEach-Object { Write-Host "  $($_.Name): $((Get-Content $_.FullName) -join ' | ')" }
Get-ChildItem $shimDir -Filter 'ghc.shim' | ForEach-Object { Write-Host "  $($_.Name): $((Get-Content $_.FullName) -join ' | ')" }
Get-ChildItem $ghcBin -Filter '*.exe' | ForEach-Object { Write-Host "  $($_.Name) $($_.Length) bytes" }
$dir = Join-Path $base "probe-wrap-$cjk"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$wrapper = Join-Path $ghcBin 'ghc-pkg.exe'
Init $wrapper "GHC bin ghc-pkg.exe (unversioned), absolute path" (Join-Path $dir 'wrapper-abs.db') (Join-Path $dir 'wrapper-abs.db')
Set-Content -Path (Join-Path $dir 'M.hs') -Value 'module M where'
foreach ($g in @((Join-Path $ghcBin 'ghc.exe'), (Join-Path $ghcBin "ghc-$ver.exe"))) {
  & $g -c (Join-Path $dir 'M.hs') 2>&1 | ForEach-Object { Write-Host "    $_" }
  Write-Host ("  {0} -c on the module: exit={1} object={2}" -f (Split-Path -Leaf $g), $LASTEXITCODE, (Test-Path -LiteralPath (Join-Path $dir 'M.o')))
  Remove-Item -ErrorAction SilentlyContinue -LiteralPath (Join-Path $dir 'M.o'), (Join-Path $dir 'M.hi')
}
exit 0
