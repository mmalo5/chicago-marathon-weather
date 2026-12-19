# prep-data.R
# Builds the small summary tables the app reads.
# Run from the project root: source("R/prep-data.R")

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

# ---- Transform -----------------------------------------------------------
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
    quartile = ntile(finish_sec, 4),                      # 1 = fastest
    top1pct  = finish_sec <= quantile(finish_sec, 0.01)
  ) |>
  ungroup()

# Checks: stop the script if something is wrong
stopifnot(
  nrow(results) > 930000,
  n_distinct(results$year) == 25,
  all(results$finish_sec > 7000)   # world record is ~2:00:35 = 7235 s
)

