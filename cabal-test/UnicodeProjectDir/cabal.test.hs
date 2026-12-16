import Test.Cabal.Prelude

import qualified Data.Map as Map
import Distribution.Pretty (prettyShow)
import Distribution.Simple.Compiler (compilerProperties, compilerVersion)
import Distribution.Simple.Utils (copyDirectoryRecursive)
import Distribution.Verbosity (defaultVerbosityHandles, mkVerbosity, silent)
import System.Directory (doesFileExist)
import System.IO (hSetEncoding, stderr, stdout, utf8)

-- | On Windows, GHC's bin\ghc.exe is a wrapper that turns characters outside
-- the ANSI code page into '?' (#12764); the program it wraps doesn't.
ghcForUnicodePaths :: TestM FilePath
ghcForUnicodePaths = do
  env <- getTestEnv
  let comp = testCompiler env
      versioned libdir =
        takeDirectory libdir </> "bin" </> ("ghc-" ++ prettyShow (compilerVersion comp)) <.> "exe"
  case Map.lookup "LibDir" (compilerProperties comp) of
    Just libdir | isWindows -> do
      exists <- liftIO $ doesFileExist (versioned libdir)
      return (if exists then versioned libdir else testCompilerPath env)
    _ -> return (testCompilerPath env)

main = do
  hSetEncoding stdout utf8
  hSetEncoding stderr utf8
  cabalTest . recordMode DoNotRecord $ do
    env <- getTestEnv
    ghc <- ghcForUnicodePaths
    liftIO $ putStrLn ("Using GHC at " ++ ghc)
    let dir = testCurrentDir env </> "proj-文档"
    liftIO $ copyDirectoryRecursive (mkVerbosity defaultVerbosityHandles silent) (testCurrentDir env </> "proj") dir
    withDirectory "proj-文档" $
      cabal "v2-build" ["-w", ghc, "--builddir", dir </> "dist", "all"]
    liftIO $ do
      built <- doesFileExist (dir </> "dist" </> "cache" </> "plan.json")
      putStrLn ("build directory inside proj-文档: " ++ show built)
