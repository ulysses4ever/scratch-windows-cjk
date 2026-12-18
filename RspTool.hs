import Control.Monad (when)
import GHC.IO.Encoding (getFileSystemEncoding, getLocaleEncoding, utf8)
import System.Environment (getArgs)
import System.IO

-- | @encodings@ prints the encodings in effect. @write ENC FILE ARG@ writes a
-- response file naming @ARG@ the way Cabal does, with 'hPutStr', in the
-- locale encoding or, for @utf8@, in UTF-8.
main :: IO ()
main = do
  args <- getArgs
  case args of
    ["encodings"] -> do
      loc <- getLocaleEncoding
      fs <- getFileSystemEncoding
      putStrLn ("locale encoding " ++ show loc ++ ", file system encoding " ++ show fs)
    ["write", enc, out, arg] -> do
      h <- openFile out WriteMode
      when (enc == "utf8") (hSetEncoding h utf8)
      hPutStr h (unlines ["-fno-code", arg])
      hClose h
    _ -> error "usage: rsptool encodings | write (locale|utf8) FILE ARG"
