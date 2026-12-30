# prep-data.R
# Builds the small summary tables the app reads.
# Run from the project root: source("scripts/prep-data.R")

library(readr)
library(dplyr)

# Extract 
raw_url <- "https://github.com/mmalo5/chicago-marathon-weather/releases/download/data-v1/chicago-marathon-2000-2025.zip"
raw_zip <- "data-raw/chicago-marathon-2000-2025.zip"

if (!file.exists(raw_zip)) {
  options(timeout = 300)
  download.file(raw_url, raw_zip, mode = "wb")
}

results_raw <- read_delim(
  raw_zip, delim = ";",
  col_types = cols(.default = col_character()) # read everything as text first
)

# Quick profile
nrow(results_raw) # expect 931958
count(results_raw, year) # 25 years, no 2020
count(results_raw, gender)

# Transform 
# Known source problems (see NOTES.md): athlete_id partly in scientific
# notation, pace column garbled, half split ~94% missing. Not used.
results <- results_raw |>
  transmute(
    year        = as.integer(year),
    gender      = gender,
    age_group   = age_group,
    finish_sec  = as.numeric(finish_time_seconds)
  ) |>
  filter(!is.na(finish_sec), finish_sec > 0) |>
  group_by(year) |>
  mutate(
    quartile = ntile(finish_sec, 4), # 1 = fastest
    top1pct  = finish_sec <= quantile(finish_sec, 0.01)
  ) |>
  ungroup()

# Checks: stop the script if something is wrong
stopifnot(
  nrow(results) > 930000,
  n_distinct(results$year) == 25,
  all(results$finish_sec > 7000) # world record is ~2:00:35 = 7235 s
)

# Weather
# Race dates: second Sunday of October, except 2000 and 2006 (Oct 22).
# Taken from the original STAT 385 weather file; 2026 added.
race_dates <- as.Date(c(
  "2000-10-22", "2001-10-07", "2002-10-13", "2003-10-12", "2004-10-10",
  "2005-10-09", "2006-10-22", "2007-10-07", "2008-10-12", "2009-10-11",
  "2010-10-10", "2011-10-09", "2012-10-07", "2013-10-13", "2014-10-12",
  "2015-10-11", "2016-10-09", "2017-10-08", "2018-10-07", "2019-10-13",
  "2021-10-10", "2022-10-09", "2023-10-08", "2024-10-13", "2025-10-12",
  "2026-10-11"
))

weather_file <- "data-raw/weather-hourly.csv"

get_weather <- function(date) {
  url <- paste0(
    "https://archive-api.open-meteo.com/v1/archive",
    "?latitude=41.8757&longitude=-87.6243", # Grant Park start/finish
    "&start_date=", date, "&end_date=", date,
    "&hourly=temperature_2m,apparent_temperature,relative_humidity_2m,",
    "dew_point_2m,precipitation,wind_speed_10m,",
    "wind_gusts_10m,cloud_cover,shortwave_radiation,snowfall",
    "&temperature_unit=fahrenheit&wind_speed_unit=mph&precipitation_unit=inch",
    "&timezone=America%2FChicago"
  )
  Sys.sleep(0.5) # be polite to the free API
  json <- jsonlite::fromJSON(url)
  as_tibble(json$hourly)
}

if (!file.exists(weather_file)) {
  weather_hourly <- bind_rows(lapply(race_dates, get_weather))
  write_csv(weather_hourly, weather_file)
}
weather_hourly <- read_csv(weather_file, show_col_types = FALSE, col_types = cols(time = col_character()))

# Race window: 7am to 3pm, same as the original analysis
weather_race <- weather_hourly |>
  mutate(time = as.POSIXct(time, format = "%Y-%m-%dT%H:%M", tz = "America/Chicago"),
         year = as.integer(format(time, "%Y")),
         hour = as.integer(format(time, "%H"))) |>
  filter(hour >= 7, hour <= 15) |>
  group_by(year) |>
  summarize(
    temp_f       = mean(temperature_2m),
    feels_like_f = mean(apparent_temperature),
    humidity_pct = mean(relative_humidity_2m),
    dew_point_f  = mean(dew_point_2m),
    precip_in    = sum(precipitation),
    wind_mph     = mean(wind_speed_10m),
    gust_max_mph = max(wind_gusts_10m),
    cloud_pct    = mean(cloud_cover),
    sun_wm2      = mean(shortwave_radiation), # solar radiation, W/m²
    snow_in      = sum(snowfall),
    temp_start_f = temperature_2m[hour == 7], # 7am start
    temp_max_f   = max(temperature_2m)
  )

stopifnot(
  nrow(weather_race) == 26,
  abs(weather_race$temp_f[weather_race$year == 2025] - 57.9) < 1.5)

peak_hours <- weather_hourly |>
  mutate(time = as.POSIXct(time, format = "%Y-%m-%dT%H:%M", tz = "America/Chicago"),
         date = as.Date(time, tz = "America/Chicago"),
         hour = as.integer(format(time, "%H"))) |>
  group_by(date) |>
  slice_max(temperature_2m, n = 1, with_ties = FALSE)

stopifnot(mean(peak_hours$hour >= 12 & peak_hours$hour <= 17) > 0.6) # ~76% in known-good data; a time zone shift drops this far lower

# 2026 race-level
# Runner-level 2026 results aren't public as a file; these are race totals
# entered by hand from Marathon Handbook (unofficial). Update each October.
races_manual <- read_csv("data-manual/races-manual.csv", show_col_types = FALSE,
                         col_types = cols(.default = col_character()))

to_sec <- function(hms) {
  parts <- strsplit(hms, ":")
  sapply(parts, function(p) {
    p <- as.numeric(p)
    p[1] * 3600 + p[2] * 60 + p[3]
  })
}

races_manual <- races_manual |>
  mutate(
    year             = as.integer(year),
    finishers        = as.integer(finishers),
    finishers_men    = as.integer(finishers_men),
    finishers_women  = as.integer(finishers_women),
    mean_sec         = to_sec(mean_time),
    median_sec       = to_sec(median_time),
    mean_men_sec     = to_sec(mean_men),
    mean_women_sec   = to_sec(mean_women),
    median_men_sec   = to_sec(median_men),
    median_women_sec = to_sec(median_women)
  )
stopifnot(
  nrow(races_manual) == 1,
  races_manual$finishers == races_manual$finishers_men + races_manual$finishers_women + 213, # 149 non-binary + 64 not stated
  races_manual$mean_sec > races_manual$median_sec # right skew, like 2000-2025
)


# Summaries
# By year: 2000-2025 from runner-level results
by_year_kaggle <- results |>
  group_by(year) |>
  summarize(
    finishers        = n(),
    mean_sec         = mean(finish_sec),
    median_sec       = median(finish_sec),
    mean_men_sec     = mean(finish_sec[gender == "Man"]),
    mean_women_sec   = mean(finish_sec[gender == "Woman"]),
    median_men_sec   = median(finish_sec[gender == "Man"]),
    median_women_sec = median(finish_sec[gender == "Woman"])
  ) |>
  mutate(source = "Kaggle (Ramos, ODbL)")

# Add 2026 from the manual file, then join weather
by_year <- bind_rows(
  by_year_kaggle,
  races_manual |> select(names(by_year_kaggle)) # same columns, same order
) |>
  left_join(weather_race, by = "year")

# By year and group (long format)
groups <- list(
  All     = results,
  Men     = filter(results, gender == "Man"),
  Women   = filter(results, gender == "Woman"),
  Q1      = filter(results, quartile == 1),
  Q2      = filter(results, quartile == 2),
  Q3      = filter(results, quartile == 3),
  Q4      = filter(results, quartile == 4),
  `Top 1%` = filter(results, top1pct)
)

by_year_group <- bind_rows(lapply(names(groups), function(g) {
  groups[[g]] |>
    group_by(year) |>
    summarize(n = n(), mean_sec = mean(finish_sec), median_sec = median(finish_sec)) |>
    mutate(group = g)
})) |>
  left_join(weather_race, by = "year")

stopifnot(
  nrow(by_year) == 26,          # how many races?
  nrow(by_year_group) == 200,    # races with runner data x groups
  !anyNA(by_year$temp_f)
)

dir.create("data", showWarnings = FALSE)
write_csv(by_year, "data/by-year.csv")
write_csv(by_year_group, "data/by-year-group.csv")

