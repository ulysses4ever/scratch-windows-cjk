# Does a library build in a directory with non-ASCII characters, with
# cabal-install 3.14 (GHC's arguments on the command line) and 3.16 (GHC's
# arguments in a response file)? Both get GHC's versioned binary, so GHC's
# wrapper is not involved. One directory has a character that code page 1252
# has (e with acute), the other has CJK characters that it lacks.
$ErrorActionPreference = 'Continue'
$cjk = [string][char]0x6587 + [char]0x6863
$lat = [string][char]0x00E9
$ver = (ghc --numeric-version).Trim()
$ghc = Join-Path (ghcup whereis --directory ghc $ver).Trim() "ghc-$ver.exe"
cabal update -v0
foreach ($cv in @('3.14.2.0', '3.16.0.0')) {
  ghcup install cabal $cv 2>&1 | Select-Object -Last 1 | ForEach-Object { Write-Host "  $_" }
}
foreach ($pair in @(@('e-acute', $lat), @('cjk', $cjk))) {
  $name = $pair[0]
  $root = Join-Path $env:RUNNER_TEMP "rsp-cabal-$($pair[1])"
  New-Item -ItemType Directory -Force -Path (Join-Path $root 'proj') | Out-Null
  Set-Content (Join-Path $root 'proj\cabal.project') 'packages: .'
  Set-Content (Join-Path $root 'proj\p.cabal') @'
cabal-version: 2.4
name: p
version: 0

library
  exposed-modules: P
  build-depends: base
  default-language: Haskell2010
'@
  Set-Content (Join-Path $root 'proj\P.hs') "module P where`nanswer :: Int`nanswer = 42"
  Push-Location (Join-Path $root 'proj')
  foreach ($cv in @('3.14.2.0', '3.16.0.0')) {
    $cabal = (ghcup whereis cabal $cv).Trim()
    foreach ($cp in @(1252, 65001)) {
      chcp $cp | Out-Null
      & $cabal build all -w $ghc --builddir (Join-Path $root "dist-$cv-$cp") 2>&1 | Select-Object -Last 6 | ForEach-Object { Write-Host "      $_" }
      Write-Host "  [$name] cabal-install $cv, GHC $ver, console code page ${cp}: exit=$LASTEXITCODE"
    }
  }
  Pop-Location
}
exit 0
