import GHC.IO.Encoding (getFileSystemEncoding, getLocaleEncoding)
import System.Environment (getArgs, getProgName)

main :: IO ()
main = do
  getArgs >>= print
  getProgName >>= print
  loc <- getLocaleEncoding
  fs <- getFileSystemEncoding
  putStrLn ("locale encoding " ++ show loc ++ ", file system encoding " ++ show fs)
