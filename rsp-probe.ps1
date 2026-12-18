# In which encoding does GHC read a response file on Windows?
# A helper writes the file the way Cabal does, in the locale encoding or in
# UTF-8, and GHC is asked to compile the module the file names. The strings
# are built from code points so that no file encoding matters.
$ErrorActionPreference = 'Continue'
$cjk = [string][char]0x6587 + [char]0x6863
$lat = [string][char]0x00E9
$ver = (ghc --numeric-version).Trim()
$ghc = Join-Path (ghcup whereis --directory ghc $ver).Trim() "ghc-$ver.exe"
$base = Join-Path $env:RUNNER_TEMP 'rsp'
New-Item -ItemType Directory -Force -Path $base | Out-Null
$tool = Join-Path $base 'rsptool.exe'
& $ghc -O0 -v0 -outputdir (Join-Path $base 'o') -o $tool RspTool.hs
Write-Host "GHC $ver ($ghc)"

foreach ($cp in @(1252, 65001)) {
  chcp $cp | Out-Null
  Write-Host "=== console code page ${cp}: $(& $tool encodings)"
  foreach ($pair in @(@('e-acute', $lat), @('cjk', $cjk))) {
    $name = $pair[0]
    $dir = Join-Path $base "proj-$cp-$($pair[1])"
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $dir 'Lib.hs'), "module Lib where`n")
    $src = (Join-Path $dir 'Lib.hs') -replace '\\', '/'
    & $ghc -fno-code -v0 $src 2>&1 | Select-Object -Last 4 | ForEach-Object { Write-Host "      $_" }
    Write-Host "  [$name] path on the command line: ghc exit=$LASTEXITCODE"
    foreach ($enc in @('locale', 'utf8')) {
      $rsp = Join-Path $base "$name-$cp-$enc.rsp"
      & $tool write $enc $rsp $src 2>&1 | ForEach-Object { Write-Host "      $_" }
      if ($LASTEXITCODE -ne 0) {
        Write-Host "  [$name] response file in ${enc}: could not be written"
        continue
      }
      $hex = ([System.IO.File]::ReadAllBytes($rsp) | Where-Object { $_ -ge 128 } | ForEach-Object { $_.ToString('x2') }) -join ' '
      & $ghc -v0 "@$rsp" 2>&1 | Select-Object -Last 4 | ForEach-Object { Write-Host "      $_" }
      Write-Host "  [$name] response file in $enc (non-ASCII bytes: $hex): ghc exit=$LASTEXITCODE"
    }
  }
}
exit 0
