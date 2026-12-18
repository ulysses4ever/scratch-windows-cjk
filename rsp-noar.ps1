# What is left once ar no longer gets a response file? cabal-install built
# from haskell/cabal#12774 and from its base commit, both with
# --disable-response-files (ar then gets the object files on its command
# line), under code page 1252 with GHC's versioned binary. The directories
# have CJK characters, which the code page lacks, or an e with acute, which it
# has. Projects: two libraries, one depending on the other; an executable; an
# executable linked without a manifest.
$ErrorActionPreference = 'Continue'
$cjk = [string][char]0x6587 + [char]0x6863
$lat = [string][char]0x00E9
$ver = (ghc --numeric-version).Trim()
$ghc = Join-Path (ghcup whereis --directory ghc $ver).Trim() "ghc-$ver.exe"
foreach ($d in @('base', 'pr')) {
  Get-ChildItem $d -Filter '*.tar.gz' | ForEach-Object { tar -xzf $_.FullName -C $d }
}
cabal update -v0
function Write-Package($dir, $name, $stanza, $module) {
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  Set-Content (Join-Path $dir "$name.cabal") "cabal-version: 2.4`nname: $name`nversion: 0`n`n$stanza`n  default-language: Haskell2010"
  Set-Content (Join-Path $dir $module[0]) $module[1]
}
chcp 1252 | Out-Null
foreach ($pair in @(@('cjk', $cjk), @('e-acute', $lat))) {
  $root = Join-Path $env:RUNNER_TEMP "rsp-noar-$($pair[1])"
  Write-Package (Join-Path $root 'libs\p') 'p' "library`n  exposed-modules: P`n  build-depends: base" @('P.hs', "module P where`nanswer :: Int`nanswer = 42")
  Write-Package (Join-Path $root 'libs\q') 'q' "library`n  exposed-modules: Q`n  build-depends: base, p" @('Q.hs', "module Q where`nimport P`ndouble :: Int`ndouble = 2 * answer")
  Set-Content (Join-Path $root 'libs\cabal.project') 'packages: p q'
  Write-Package (Join-Path $root 'exe') 'e' "executable e`n  main-is: Main.hs`n  build-depends: base" @('Main.hs', "main :: IO ()`nmain = print (42 :: Int)")
  Set-Content (Join-Path $root 'exe\cabal.project') 'packages: .'
  Write-Package (Join-Path $root 'exe-no-manifest') 'e' "executable e`n  main-is: Main.hs`n  build-depends: base`n  ghc-options: -fno-gen-manifest" @('Main.hs', "main :: IO ()`nmain = print (42 :: Int)")
  Set-Content (Join-Path $root 'exe-no-manifest\cabal.project') 'packages: .'
  foreach ($kind in @('libs', 'exe', 'exe-no-manifest')) {
    Push-Location (Join-Path $root $kind)
    foreach ($d in @('base', 'pr')) {
      $out = & "$env:GITHUB_WORKSPACE\$d\cabal.exe" build all -w $ghc --disable-response-files --builddir (Join-Path $root "dist-$kind-$d") 2>&1
      $code = $LASTEXITCODE
      if ($code -ne 0) {
        $out | Where-Object { "$_".Trim() -and "$_" -notmatch 'called at|HasCallStack|debug build|^Resolving|^Build profile|^In order|^ - |^Configuring|^Preprocessing|^Building|Compiling|Linking|^Error: \[Cabal' } | Select-Object -Last 3 | ForEach-Object { Write-Host "      $_" }
      }
      Write-Host "  [$($pair[0])] $kind, cabal from ${d}: exit=$code"
    }
    Pop-Location
  }
}
exit 0
