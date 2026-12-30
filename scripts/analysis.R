# analysis.R
# How much slower runners finish per 10°F warmer race-day temperature.
# Run after prep-data.R and validate.R: source("scripts/analysis.R")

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

# % slowdown per 10°F by runner group (2000-2025, n = 25 races per group)
# Log time makes the slope a % change, so groups on different scales compare fairly
pct_per_10f <- function(b) 100 * (exp(10 * b) - 1)

group_effects <- bind_rows(lapply(unique(by_year_group$group), function(g) {
  fit <- lm(log(mean_sec) ~ temp_f, data = filter(by_year_group, group == g))
  ci <- confint(fit, "temp_f")
  tibble(
    group = g,
    pct = pct_per_10f(coef(fit)["temp_f"]),
    lo  = pct_per_10f(ci[1]),
    hi  = pct_per_10f(ci[2])
  )
}))
group_effects |> arrange(pct)

# Do the quartiles really differ? Compare "same slope" vs "own slope" models
quartiles <- filter(by_year_group, group %in% c("Q1", "Q2", "Q3", "Q4"))
fit_same <- lm(log(mean_sec) ~ temp_f + group, data = quartiles) # one shared slope
fit_diff <- lm(log(mean_sec) ~ temp_f * group, data = quartiles) # each quartile its own slope
anova(fit_same, fit_diff)

# Paired comparisons: same race days, so compare within each year
# Slope > 0 means the second group slows down more per 10°F than the first
pair_gap <- function(g1, g2) {
  a <- by_year_group |> filter(group == g1) |> select(year, temp_f, sec_1 = mean_sec)
  b <- by_year_group |> filter(group == g2) |> select(year, sec_2 = mean_sec)
  d <- inner_join(a, b, by = "year") |> mutate(log_ratio = log(sec_2 / sec_1))
  fit <- lm(log_ratio ~ temp_f, data = d)
  ci <- confint(fit, "temp_f")
  tibble(
    comparison = paste(g2, "vs", g1),
    extra_pct = pct_per_10f(coef(fit)["temp_f"]), # extra % slowdown per 10°F
    lo = pct_per_10f(ci[1]),
    hi = pct_per_10f(ci[2]),
    p = summary(fit)$coefficients["temp_f", 4]
  )
}
bind_rows(
  pair_gap("Q1", "Q4"),
  pair_gap("Top 1%", "Q4"),
  pair_gap("Top 1%", "Q1")
)

# Other weather: does each factor add anything beyond temperature?
# One at a time alongside temp_f (n = 26 is too small for many at once).
# Effects are minutes per 1 SD change, so different units compare fairly.
extras <- c("dew_point_f", "wind_mph", "gust_max_mph", "cloud_pct", "sun_wm2", "precip_in")

extra_effects <- bind_rows(lapply(extras, function(x) {
  fit <- lm(reformulate(c("temp_f", x), response = "mean_sec"), data = by_year)
  ci <- confint(fit)[x, ]
  s <- sd(by_year[[x]])
  tibble(
    variable = x,
    min_per_sd = coef(fit)[x] * s / 60,
    lo = ci[1] * s / 60,
    hi = ci[2] * s / 60,
    p = summary(fit)$coefficients[x, 4],
    temp_min_per_10f = coef(fit)["temp_f"] * 10 / 60 # does the temp effect hold?
  )
}))
extra_effects
write_csv(extra_effects, "data/weather-extras.csv")

# Which temperature measure fits best? (alternatives, not added together)
sapply(c("temp_f", "temp_start_f", "temp_max_f", "feels_like_f"), function(x)
  summary(lm(reformulate(x, response = "mean_sec"), data = by_year))$r.squared)

sum(by_year$snow_in) # snow on any race day?

# Save results for the app
min_per_10f <- function(fit, label) {
  ci <- confint(fit, "temp_f") * 10 / 60
  tibble(model = label, group = "All", estimate = coef(fit)["temp_f"] * 10 / 60,
         lo = ci[1], hi = ci[2], unit = "min per 10°F", n = nobs(fit))
}

model_results <- bind_rows(
  min_per_10f(fit_temp, "All races"),
  min_per_10f(fit_trend, "Controlling for year"),
  min_per_10f(fit_no2007, "Without 2007"),
  group_effects |>
    transmute(model = "By group", group, estimate = pct, lo, hi,
              unit = "% per 10°F", n = 25L)
)

stopifnot(
  nrow(model_results) == 11, # 3 headline rows + 8 groups
  all(model_results$lo < model_results$estimate & model_results$estimate < model_results$hi)
)

write_csv(model_results, "data/model-results.csv")