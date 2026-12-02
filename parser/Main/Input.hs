module Main.Input where

import Data.List (uncons)
import Data.List.Split (splitOn)
import Data.Maybe (mapMaybe)
import Data.Time (UTCTime, addUTCTime, defaultTimeLocale, formatTime, parseTimeOrError)
import Main.Base
import System.FilePath (takeBaseName)

-- One file is one year, named after it (2024.txt)
parseFile :: FilePath -> String -> Yearly
parseFile file content = Yearly yearName daysRest daysWork
  where
    yearName = takeBaseName file
    daysRest = parse content Rest
    daysWork = parse content Work

-- The holidays of one status (rest or work) in a file
parse :: String -> Status -> [Holiday]
parse content status = zip names dates >>= uncurry toHolidays
  where
    names = Group status . rawName <$> raw
    dates = parseDates . rawDate status <$> raw
    raw = parseRaw content

-- A line is name;rest;work, work being optional. // starts a comment
parseRaw :: String -> [HolidayRaw]
parseRaw content = mapMaybe (toHolidayRaw . splitOn ";") eventsRaw
  where
    eventsRaw = mapMaybe (fmap fst . uncons . words) uncomment
    uncomment = mapMaybe (fmap fst . uncons . splitOn "//") $ lines content

-- Dates and ranges separated by commas, as days numbered 1 to n
parseDates :: String -> [Date]
parseDates ranges = zipWith3 Date [1 ..] (repeat $ length dates) dates
  where
    dates = splitOn "," ranges >>= parseDate . splitOn "-"

-- One day ("2020.1.1") or a range ("2020.1.1-2020.1.3"), already split on "-"
parseDate :: [String] -> [UTCTime]
parseDate [""] = []
parseDate [single] = [parseTime single]
parseDate [start, end]
  | final < first = error $ "Invalid date range: " ++ start ++ "-" ++ end
  | otherwise = takeWhile (<= final) $ iterate (addUTCTime day) first
  where
    first = parseTime start
    final = parseTime end
    day = 24 * 60 * 60
parseDate _ = []

-- Parse date in format "2020.1.1"
parseTime :: String -> UTCTime
parseTime = parseTimeOrError True defaultTimeLocale "%Y.%-m.%-d"

-- Format date in format "2020.1.1"
printTime :: UTCTime -> String
printTime = formatTime defaultTimeLocale "%Y.%-m.%-d"
