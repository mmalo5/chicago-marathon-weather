# analysis.R
# How much slower runners finish per 10°F warmer race-day temperature.
# Run after prep-data.R and validate.R: source("R/analysis.R")

library(readr)
library(dplyr)

by_year <- read_csv("data/by-year.csv", show_col_types = FALSE)
by_year_group <- read_csv("data/by-year-group.csv", show_col_types = FALSE)

# Headline model: one row per race (n = 26)
fit_temp <- lm(mean_sec ~ temp_f, data = by_year)
summary(fit_temp)

# Slope is seconds per 1°F; convert to minutes per 10°F
slope_10f <- coef(fit_temp)["temp_f"] * 10 / 60
ci_10f <- confint(fit_temp, "temp_f", level = 0.95) * 10 / 60
slope_10f
ci_10f

# Adjust for the long-run trend: fields have grown and slowed over time,
# so temperature shouldn't get credit for that
fit_trend <- lm(mean_sec ~ temp_f + year, data = by_year)
summary(fit_trend)
confint(fit_trend, "temp_f") * 10 / 60


# Influence: does any one race drive the result?
by_year |>
  mutate(cooks_d = cooks.distance(fit_temp)) |>
  arrange(desc(cooks_d)) |>
  select(year, temp_f, mean_sec, cooks_d) |>
  head(3)
4 / nrow(by_year) # rule of thumb: look closer above this

# Refit without 2007 (hottest race, and censored: stopped ~3.5 h in)
fit_no2007 <- lm(mean_sec ~ temp_f, data = filter(by_year, year != 2007))
coef(fit_no2007)["temp_f"] * 10 / 60
confint(fit_no2007, "temp_f") * 10 / 60

