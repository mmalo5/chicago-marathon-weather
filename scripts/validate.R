# validate.R
# Checks the app's summary tables against common sense and outside sources.
# Run after prep-data.R: source("scripts/validate.R")

library(readr)
library(dplyr)

by_year <- read_csv("data/by-year.csv", show_col_types = FALSE)
by_year_group <- read_csv("data/by-year-group.csv", show_col_types = FALSE)

# Completeness
stopifnot(
  nrow(by_year) == 26,
  all(table(by_year_group$group) == 25), # every group has every year
  !(2020 %in% by_year$year) # cancelled (COVID)
)

# Internal consistency: the same number computed two ways should match
all_n <- by_year_group |> filter(group == "All") |> select(year, n)
check <- inner_join(by_year, all_n, by = "year")
stopifnot(all(check$finishers == check$n))

# Common sense
stopifnot(
  all(by_year$mean_men_sec < by_year$mean_women_sec), # men faster on average every year
  all(by_year$mean_sec[by_year$year != 2007] > by_year$median_sec[by_year$year != 2007]), # right skew, except 2007 (race stopped ~3.5 h in, slow tail cut off)
  all(by_year$temp_f > 30 & by_year$temp_f < 90) # plausible October temps
)

# Group order: Top 1% < Q1 < Q2 < Q3 < Q4 in every year
order_ok <- by_year_group |>
  group_by(year) |>
  summarize(ok = !is.unsorted(mean_sec[match(c("Top 1%", "Q1", "Q2", "Q3", "Q4"), group)]))
stopifnot(all(order_ok$ok))

# Outside sources: finisher counts vs official press releases
official <- tibble(
  year = c(2025, 2026),
  official_finishers = c(54383, 54601) # from Bank of America press releases
)
compare <- inner_join(by_year, official, by = "year") |>
  mutate(pct_diff = 100 * (finishers - official_finishers) / official_finishers)
print(compare |> select(year, finishers, official_finishers, pct_diff))
stopifnot(all(abs(compare$pct_diff) < 1)) # within 1%

message("All validation checks passed.")