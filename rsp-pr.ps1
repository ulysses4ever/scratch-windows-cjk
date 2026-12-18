# Does haskell/cabal#12774 make a build work that fails on its base commit?
# The workflow downloads both cabal-install binaries from haskell/cabal's CI.
# A library and an executable-only package are built in a directory with CJK
# characters under code page 1252, with GHC's versioned binary and with its
# wrapper.
$ErrorActionPreference = 'Continue'
$cjk = [string][char]0x6587 + [char]0x6863
$ver = (ghc --numeric-version).Trim()
$bin = (ghcup whereis --directory ghc $ver).Trim()
foreach ($d in @('base', 'pr')) {
  Get-ChildItem $d -Filter '*.tar.gz' | ForEach-Object { tar -xzf $_.FullName -C $d }
  Write-Host "$d`: $(& "$PWD\$d\cabal.exe" --version | Select-Object -First 1)"
}
cabal update -v0
$root = Join-Path $env:RUNNER_TEMP "rsp-pr-$cjk"
foreach ($kind in @('lib', 'exe')) {
  $proj = Join-Path $root $kind
  New-Item -ItemType Directory -Force -Path $proj | Out-Null
  Set-Content (Join-Path $proj 'cabal.project') 'packages: .'
  $stanza = if ($kind -eq 'lib') { "library`n  exposed-modules: P" } else { "executable p`n  main-is: P.hs" }
  Set-Content (Join-Path $proj 'p.cabal') "cabal-version: 2.4`nname: p`nversion: 0`n`n$stanza`n  build-depends: base`n  default-language: Haskell2010"
  $module = if ($kind -eq 'lib') { "module P where`nanswer :: Int`nanswer = 42" } else { "main :: IO ()`nmain = print (42 :: Int)" }
  Set-Content (Join-Path $proj 'P.hs') $module
}
chcp 1252 | Out-Null
foreach ($kind in @('lib', 'exe')) {
  Push-Location (Join-Path $root $kind)
  foreach ($d in @('base', 'pr')) {
    foreach ($pair in @(@('versioned', "$bin\ghc-$ver.exe"), @('wrapper', "$bin\ghc.exe"))) {
      $out = & "$env:GITHUB_WORKSPACE\$d\cabal.exe" build all -w $pair[1] --builddir (Join-Path $root "dist-$kind-$d-$($pair[0])") 2>&1
      $code = $LASTEXITCODE
      $out | Where-Object { "$_".Trim() -and "$_" -notmatch 'called at|HasCallStack|debug build|^Resolving|^Build profile|^In order| - p-0' } | Select-Object -Last 7 | ForEach-Object { Write-Host "      $_" }
      Write-Host "  [$kind] cabal from $d, $($pair[0]) GHC ${ver}: exit=$code"
    }
  }
  Pop-Location
}
exit 0
