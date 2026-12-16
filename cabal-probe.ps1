# Does a whole cabal build work in a directory with CJK characters, when cabal
# is given GHC's unversioned wrapper, and when it is given the versioned binary?
# The project has a library with a dependency from Hackage (built into a store
# in the same directory) and an executable.
$ErrorActionPreference = 'Continue'
$cjk = [string][char]0x6587 + [char]0x6863
$ver = (ghc --numeric-version).Trim()
$bin = (ghcup whereis --directory ghc $ver).Trim()
$root = Join-Path $env:RUNNER_TEMP "cabal-$cjk"
New-Item -ItemType Directory -Force -Path (Join-Path $root 'proj\app') | Out-Null
Set-Content (Join-Path $root 'proj\cabal.project') 'packages: .'
Set-Content (Join-Path $root 'proj\p.cabal') @'
cabal-version: 2.4
name: p
version: 0

library
  exposed-modules: P
  build-depends: base, data-default-class
  default-language: Haskell2010

executable p-exe
  main-is: Main.hs
  hs-source-dirs: app
  build-depends: base, p
  default-language: Haskell2010
'@
Set-Content (Join-Path $root 'proj\P.hs') "module P where`nimport Data.Default.Class`nanswer :: Int`nanswer = 42"
Set-Content (Join-Path $root 'proj\app\Main.hs') "import P`nmain :: IO ()`nmain = print answer"
cabal --version
cabal update -v0
Push-Location (Join-Path $root 'proj')
foreach ($pair in @(@('wrapper', "$bin\ghc.exe"), @('versioned', "$bin\ghc-$ver.exe"))) {
  $label = $pair[0]; $w = $pair[1]
  Write-Host "=== cabal build with the $label ($w)"
  cabal --store-dir (Join-Path $root "store-$label") build all -w $w --builddir (Join-Path $root "dist-$label") 2>&1 | Select-Object -Last 12 | ForEach-Object { Write-Host "    $_" }
  Write-Host "  build exit=$LASTEXITCODE"
  $out = cabal --store-dir (Join-Path $root "store-$label") list-bin p-exe -w $w --builddir (Join-Path $root "dist-$label") 2>$null
  if ($out -and (Test-Path -LiteralPath $out)) { Write-Host "  running it: $(& $out)" } else { Write-Host "  no executable" }
}
Pop-Location
exit 0
