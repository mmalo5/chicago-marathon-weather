# Project notes

## Baseline: old app (mmalo5.shinyapps.io/final_shiny_app)
Measured 2026-12-18, Chrome incognito.

### Load time
- Cold start (app asleep): ~45 s
- Warm (app already running): 2-3 s

### Issues
#### Speed
- App unzips and processes 930k rows on every cold start
#### Accuracy and statistics
- About page says "official results"; source is Kaggle (Ramos, ODbL)
- Slope per °F differs across pages (0.5 vs 0.66 min); no confidence intervals
- Quartile claim based on R², not effect size; n = 25 races not stated
- Overview mentions wind and precipitation; app doesn't analyze wind
#### Presentation
- Times in decimal hours (4.27); want h:mm
- Results and Distributions charts are static images; want interactive
- Plot titles cut off at narrower widths
- Map tiles show "API KEY REQUIRED" (CARTO)
- Elite vs. General on one axis hides the slopes
- Typos: "Weather Performance", "reesults", "volunteered at spectated at", "Proof:" heading
- Inconsistent styling (purple title, plotly toolbar)

## Validation (Dec 27)
Run `source("scripts/validate.R")` after `scripts/prep-data.R`. All checks pass.

- Finisher counts match the official results site within 1%:
  2025 Kaggle 54,316 vs official 54,383 (-0.12%), source: https://results.chicagomarathon.com/2025/?pid=start&pidp=start
  2026 Handbook 54,581 vs official 54,601 (-0.04%), source: https://results.chicagomarathon.com/2026/?pid=start&pidp=start
- 2007 is the one year with mean < median. The race was stopped ~3.5 h in
  for heat, so the slow tail is missing (censored). Report results with and
  without 2007.
- Finishes over 6.5 hr (course limit): 25,061 runners (2.7%), longest 11.4 hr.
  Kept: they're included in the official finisher counts above, and dropping
  them would understate the heat effect (more runners slow down in hot years).
- 2020 has no race (COVID). 2021 had a smaller field (26,081).

## Analysis (Dec 27)
`scripts/analysis.R`. One row per race (n = 26), mean finish time vs. average
temperature 7am–3pm.

- Headline: +6.6 min per 10°F (95% CI 3.9 to 9.3), R² = 0.52
- Controlling for year: +6.8 min (4.0 to 9.6); year trend not significant (p = 0.52)
- Without 2007: +5.8 min (2.9 to 8.7). Still clearly above zero.
- Most influential races (Cook's D, cutoff 4/n = 0.15): 2007 (0.24, hottest)
  and 2009 (0.19, cold but slow). They pull in opposite directions.
- App will show results both with and without 2007.
- Runner groups (log time, % slower per 10°F): All 2.5% (1.5 to 3.5),
  Top 1% 1.3%, Q1 2.2%, Q2 2.8%, Q3 2.9%, Q4 2.2%, Men 2.8%, Women 2.1%.
- Quartiles don't differ (interaction test p = 0.79; paired Q4 vs Q1 p = 0.99).
  Same % for everyone means slower runners lose more minutes.
- Top 1% may slow less (paired vs Q1 p = 0.066): suggestive, not conclusive.
- Caveat: 2007 censoring removes the slowest runners, so Q4's heat effect is
  likely understated.
- No extra effect from wind, gusts, cloud, sun or rain; 
  dew point inconclusive because of collinearity; temp effect steady at 6.5–6.8; 
  7am–3pm average fits best; no snow
- Results saved to data/model-results.csv and data/weather-extras.csv for the app.