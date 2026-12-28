# Baseline: old app (mmalo5.shinyapps.io/final_shiny_app)
Measured 2026-12-18, Chrome incognito.

## Load time
- Cold start (app asleep): ~45 s
- Warm (app already running): 2–3 s

## Issues
### Speed
- App unzips and processes 930k rows on every cold start
### Accuracy and statistics
- About page says "official results"; source is Kaggle (Ramos, ODbL)
- Slope per °F differs across pages (0.5 vs 0.66 min); no confidence intervals
- Quartile claim based on R², not effect size; n = 25 races not stated
- Overview mentions wind and precipitation; app doesn't analyze wind
### Presentation
- Times in decimal hours (4.27); want h:mm
- Results and Distributions charts are static images; want interactive
- Plot titles cut off at narrower widths
- Map tiles show "API KEY REQUIRED" (CARTO)
- Elite vs. General on one axis hides the slopes
- Typos: "Weather Performance", "reesults", "volunteered at spectated at", "Proof:" heading
- Inconsistent styling (purple title, plotly toolbar)


## Validation (Dec 27)

Run `source("R/validate.R")` after `R/prep-data.R`. All checks pass.

- Finisher counts match official press releases within 1%:
  2025 Kaggle 54,316 vs official 54,383 (-0.12%), source: https://results.chicagomarathon.com/2025/?pid=start&pidp=start
  2026 Handbook 54,581 vs official 54,601 (-0.04%), source: https://results.chicagomarathon.com/2026/?pid=start&pidp=start
- 2007 is the one year with mean < median. The race was stopped ~3.5 h in
  for heat, so the slow tail is missing (censored). Report results with and
  without 2007.
- Finishes over 6.5 hr (course limit): 25,061 runners (2.7%), longest 11.4 hr.
  Kept: they're included in the official finisher counts above, and dropping
  them would understate the heat effect (more runners slow down in hot years).


