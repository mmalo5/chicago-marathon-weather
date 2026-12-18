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