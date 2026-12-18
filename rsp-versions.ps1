# A library in a directory with e-acute, under code page 1252, built by
# cabal-install 3.18.2.0 and by master (a54588b1a, from haskell/cabal's CI),
# with GHC's versioned binary.
$ErrorActionPreference = 'Continue'
$lat = [string][char]0x00E9
$ver = (ghc --numeric-version).Trim()
$ghc = Join-Path (ghcup whereis --directory ghc $ver).Trim() "ghc-$ver.exe"
Get-ChildItem head -Filter '*.tar.gz' | ForEach-Object { tar -xzf $_.FullName -C head }
foreach ($v in @('3.16.0.0', '3.18.2.0')) { ghcup install cabal $v 2>&1 | Select-Object -Last 1 | ForEach-Object { Write-Host "  $_" } }
$cabals = @(@('3.16.0.0', (ghcup whereis cabal 3.16.0.0).Trim()), @('3.18.2.0', (ghcup whereis cabal 3.18.2.0).Trim()), @('master a54588b1a', "$env:GITHUB_WORKSPACE\head\cabal.exe"))
foreach ($c in $cabals) { Write-Host "$($c[0]): $(& $c[1] --version | Select-Object -First 1)" }
cabal update -v0
$root = Join-Path $env:RUNNER_TEMP "rsp-versions-$lat"
New-Item -ItemType Directory -Force -Path $root | Out-Null
Set-Content (Join-Path $root 'cabal.project') 'packages: .'
Set-Content (Join-Path $root 'p.cabal') "cabal-version: 2.4`nname: p`nversion: 0`n`nlibrary`n  exposed-modules: P`n  build-depends: base`n  default-language: Haskell2010"
Set-Content (Join-Path $root 'P.hs') "module P where`nanswer :: Int`nanswer = 42"
chcp 1252
Push-Location $root
foreach ($c in $cabals) {
  $out = & $c[1] build all -v3 -w $ghc --builddir (Join-Path $root "dist-$($c[0] -replace ' ', '-')") 2>&1
  $code = $LASTEXITCODE
  $i = 0; $lines = @($out | ForEach-Object { "$_" })
  for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match 'ar.*\.rsp contents|llvm-ar|commitBuffer|decode|locale|encoding') { Write-Host "      $($lines[$i].Trim())"; if ($lines[$i] -match 'contents') { Write-Host "      $($lines[$i+1])" } } }
  Write-Host "  library in proj-e-acute, cabal-install $($c[0]), GHC $ver, code page 1252: exit=$code"
}
Pop-Location
exit 0
