# Design spec: Chicago Marathon weather app v2

## Purpose
Audience: Runners curious about race-day weather, and recruiters and hiring managers for data roles
Main question: How much does heat slow down Chicago Marathon runners, and does it affect certain groups more than others?

## Pages
### Overview
- Hero headline: Each 10°F warmer is linked to about 6.6 minutes slower average Chicago Marathon finish times.
- 4 value boxes (big number · short label):
  - +6.6 min · per 10°F (95% CI 3.9-9.3)
  - 2.5% · slower per 10°F, similar for every group
  - 79°F · hottest race (2007, stopped early)
  - 26 · race days analyzed
- One chart: average finish time vs. temperature, 2007 highlighted
- Data: data/by-year.csv, data/model-results.csv

### Explore
- Controls: weather variable, runner group, year range, include-2007 toggle
- Output: one summary sentence, scatter + trend line, conditions table (DT) with CSV download
- Data: data/by-year-group.csv (charts), data/by-year.csv (conditions table)

### Findings
- % slower per 10°F by group, with CIs (dot-and-range chart)
- With vs. without 2007 cards (6.6 vs. 5.8 min)
- Caption: "Across 26 Chicago Marathons, each 10°F warmer race day was associated with about 6.6 minutes slower average finish times (95% CI: 3.9 to 9.3 minutes). Because the whole range is above zero, the heat effect is very unlikely to be random noise."
- Limitations box:
  - Only 26 races, so the estimates have wide intervals
  - 2007 stopped early, so some of its slower runners are missing
  - Observational data: heat is associated with slower times, not proven to cause them
- Card: "What about humidity, wind and sun?" (data/weather-extras.csv)

### About
- Data sources and licenses:
  - Results 2000-2025: Kaggle, "Chicago Marathon 2000-2025" by Victor Ramos (ODbL)
  - 2026 totals: Marathon Handbook (unofficial), checked against the official results site
  - Weather: Open-Meteo historical weather API (CC BY 4.0)
- Methods in plain English: For each race since 2000 (no race in 2020), I averaged hourly Grant Park weather from 7am to 3pm and summarized about 930,000 finish times. A linear regression of average finish time on temperature gives the headline effect with a 95% confidence interval, and it holds up when controlling for year and when dropping 2007. For runner groups, I modeled log finish time so that effects are percentages, then tested whether the groups differ. Humidity, wind, gusts, cloud cover, sun and rain added no detectable effect beyond temperature.
- Links: GitHub repo, NOTES.md

## Style
- Colors: navy #003C68, flag blue #41B6E6, red #E4002B (highlight only), page #F5F8FB
- Fonts: Barlow Condensed (headings), Source Sans 3 (body)
- Built with bslib page_navbar and value_box

## Number formatting
- Finish times as h:mm:ss; effects to 1 decimal; temperatures to whole °F
- Every effect shown with its 95% CI

## Out of scope for v1
- Finish-time calculator
- Course map