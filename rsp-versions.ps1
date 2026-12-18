# A project in a directory with e-acute, with its library in a subdirectory
# and the default build directory, under code page 1252, built by
# cabal-install 3.18.2.0 and by master (a54588b1a, from haskell/cabal's CI)
# with GHC's versioned binary. For comparison, the same library at the
# project's root.
$ErrorActionPreference = 'Continue'
$lat = [string][char]0x00E9
$ver = (ghc --numeric-version).Trim()
$ghc = Join-Path (ghcup whereis --directory ghc $ver).Trim() "ghc-$ver.exe"
Get-ChildItem head -Filter '*.tar.gz' | ForEach-Object { tar -xzf $_.FullName -C head }
ghcup install cabal 3.18.2.0 2>&1 | Select-Object -Last 1 | ForEach-Object { Write-Host "  $_" }
$cabals = @(@('3.18.2.0', (ghcup whereis cabal 3.18.2.0).Trim()), @('master-a54588b1a', "$env:GITHUB_WORKSPACE\head\cabal.exe"))
cabal update -v0
$pcabal = "cabal-version: 2.4`nname: p`nversion: 0`n`nlibrary`n  exposed-modules: P`n  build-depends: base`n  default-language: Haskell2010"
$phs = "module P where`nanswer :: Int`nanswer = 42"
chcp 1252
foreach ($layout in @('subdirectory', 'root')) {
  foreach ($c in $cabals) {
    $root = Join-Path $env:RUNNER_TEMP "proj-$lat-$layout-$($c[0])"
    $pkg = if ($layout -eq 'subdirectory') { Join-Path $root 'p' } else { $root }
    New-Item -ItemType Directory -Force -Path $pkg | Out-Null
    Set-Content (Join-Path $root 'cabal.project') $(if ($layout -eq 'subdirectory') { 'packages: p' } else { 'packages: .' })
    Set-Content (Join-Path $pkg 'p.cabal') $pcabal
    Set-Content (Join-Path $pkg 'P.hs') $phs
    Push-Location $root
    $out = & $c[1] build all -w $ghc 2>&1
    $code = $LASTEXITCODE
    $out | Where-Object { "$_" -match 'llvm-ar|commitBuffer|decode' } | Select-Object -Last 1 | ForEach-Object { Write-Host "      $("$_".Trim())" }
    Write-Host "  library in the $layout of a project in proj-e-acute, cabal-install $($c[0]), GHC $ver, code page 1252: exit=$code"
    Pop-Location
  }
}
exit 0
