# Does writing ar's response file in UTF-8 get a build through? Three
# cabal-install binaries: the base commit of haskell/cabal#12774, the pull
# request, and the pull request with ar-rsp-encoding.patch (built by the
# workflow). All get GHC's versioned binary. Directories with CJK characters,
# which code page 1252 lacks, and with an e with acute, which it has.
# Projects: two libraries, one depending on the other; an executable; an
# executable linked without a manifest; a library with an executable.
$ErrorActionPreference = 'Continue'
$cjk = [string][char]0x6587 + [char]0x6863
$lat = [string][char]0x00E9
$ver = (ghc --numeric-version).Trim()
$ghc = Join-Path (ghcup whereis --directory ghc $ver).Trim() "ghc-$ver.exe"
foreach ($d in @('base', 'pr')) {
  Get-ChildItem $d -Filter '*.tar.gz' | ForEach-Object { tar -xzf $_.FullName -C $d }
}
$cabals = @(@('base', "$env:GITHUB_WORKSPACE\base\cabal.exe"), @('pr', "$env:GITHUB_WORKSPACE\pr\cabal.exe"), @('pr+arfix', $env:ARFIX_CABAL))
function Write-Package($dir, $name, $stanza, $files) {
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  Set-Content (Join-Path $dir "$name.cabal") "cabal-version: 2.4`nname: $name`nversion: 0`n`n$stanza"
  foreach ($f in $files) {
    New-Item -ItemType Directory -Force -Path (Split-Path (Join-Path $dir $f[0])) | Out-Null
    Set-Content (Join-Path $dir $f[0]) $f[1]
  }
}
$main = "main :: IO ()`nmain = print (42 :: Int)"
foreach ($pair in @(@('cjk', $cjk), @('e-acute', $lat))) {
  $root = Join-Path $env:RUNNER_TEMP "rsp-arfix-$($pair[1])"
  Write-Package (Join-Path $root 'libs\p') 'p' "library`n  exposed-modules: P`n  build-depends: base`n  default-language: Haskell2010" @(, @('P.hs', "module P where`nanswer :: Int`nanswer = 42"))
  Write-Package (Join-Path $root 'libs\q') 'q' "library`n  exposed-modules: Q`n  build-depends: base, p`n  default-language: Haskell2010" @(, @('Q.hs', "module Q where`nimport P`ndouble :: Int`ndouble = 2 * answer"))
  Set-Content (Join-Path $root 'libs\cabal.project') 'packages: p q'
  Write-Package (Join-Path $root 'exe') 'e' "executable e`n  main-is: Main.hs`n  build-depends: base`n  default-language: Haskell2010" @(, @('Main.hs', $main))
  Set-Content (Join-Path $root 'exe\cabal.project') 'packages: .'
  Write-Package (Join-Path $root 'exe-no-manifest') 'e' "executable e`n  main-is: Main.hs`n  build-depends: base`n  ghc-options: -fno-gen-manifest`n  default-language: Haskell2010" @(, @('Main.hs', $main))
  Set-Content (Join-Path $root 'exe-no-manifest\cabal.project') 'packages: .'
  Write-Package (Join-Path $root 'lib-exe') 'f' "library`n  exposed-modules: F`n  build-depends: base`n  default-language: Haskell2010`n`nexecutable f-exe`n  main-is: Main.hs`n  hs-source-dirs: app`n  build-depends: base, f`n  default-language: Haskell2010" @(@('F.hs', "module F where`nanswer :: Int`nanswer = 42"), @('app\Main.hs', "import F`nmain :: IO ()`nmain = print answer"))
  Set-Content (Join-Path $root 'lib-exe\cabal.project') 'packages: .'
  foreach ($cp in @(1252, 65001)) {
    chcp $cp | Out-Null
    foreach ($kind in @('libs', 'exe', 'exe-no-manifest', 'lib-exe')) {
      Push-Location (Join-Path $root $kind)
      foreach ($c in $cabals) {
        $out = & $c[1] build all -w $ghc --builddir (Join-Path $root "dist-$kind-$($c[0])-$cp") 2>&1
        $code = $LASTEXITCODE
        if ($code -ne 0) {
          $out | Where-Object { "$_".Trim() -and "$_" -notmatch 'called at|HasCallStack|debug build|^Resolving|^Build profile|^In order|^ - |^Configuring|^Preprocessing|^Building|Compiling|Linking|^Error: \[Cabal|^Failed to build' } | Select-Object -Last 2 | ForEach-Object { Write-Host "      $("$_".Trim())" }
        }
        Write-Host "  [$($pair[0]), code page $cp] $kind, cabal from $($c[0]): exit=$code"
      }
      Pop-Location
    }
  }
}
exit 0
