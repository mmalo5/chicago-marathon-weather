# app.R
# Chicago Marathon weather app v2
# Run from the project root: shiny::runApp()

library(shiny)
library(bslib)
library(readr)
library(dplyr)
library(plotly)
library(DT)

# Data: small tables built by scripts/prep-data.R and scripts/analysis.R
by_year        <- read_csv("data/by-year.csv", show_col_types = FALSE)
by_year_group  <- read_csv("data/by-year-group.csv", show_col_types = FALSE)
model_results  <- read_csv("data/model-results.csv", show_col_types = FALSE)
weather_extras <- read_csv("data/weather-extras.csv", show_col_types = FALSE)

# Helpers
fmt_hms <- function(sec) {
  sec <- round(sec)
  sprintf("%d:%02d:%02d", sec %/% 3600, (sec %% 3600) %/% 60, sec %% 60)
}
to_time <- function(sec) as.POSIXct(sec, origin = "1970-01-01", tz = "UTC") # lets plotly show h:mm axes

headline <- filter(model_results, model == "All races")
all_pct  <- filter(model_results, model == "By group", group == "All")
hottest  <- slice_max(by_year, temp_f, n = 1)

# Theme: colors and fonts from DESIGN.md
theme <- bs_theme(
  version = 5,
  bg = "#F5F8FB", fg = "#1B2A3A",
  primary = "#003C68", secondary = "#41B6E6", danger = "#E4002B",
  heading_font = font_google("Barlow Condensed", local = FALSE), # local = FALSE: browser loads fonts, faster start
  base_font = font_google("Source Sans 3", local = FALSE)
)

# UI
ui <- page_navbar(
  title = "Chicago Marathon Weather",
  theme = theme,
  nav_panel(
    "Overview",
    h2("Each 10°F warmer is linked to about 6.6 minutes slower average finish times"),
    layout_columns(
      fill = FALSE,
      value_box(
        title = "Per 10°F warmer",
        value = sprintf("+%.1f min", headline$estimate),
        sprintf("95%% CI %.1f to %.1f", headline$lo, headline$hi),
        theme = "primary"
      ),
      value_box(
        title = "Slower per 10°F",
        value = sprintf("%.1f%%", all_pct$estimate),
        "Similar for every runner group"
      ),
      value_box(
        title = "Hottest race",
        value = sprintf("%.0f°F", hottest$temp_f),
        sprintf("%d, stopped early for heat", hottest$year)
      ),
      value_box(
        title = "Race days analyzed",
        value = nrow(by_year),
        "2000–2026 (no race in 2020)"
      )
    ),
    card(
      card_header("Average finish time vs. race-day temperature"),
      plotlyOutput("overview_plot")
    )
  ),
  nav_panel("Explore", p("Coming next.")),
  nav_panel("Findings", p("Coming next.")),
  nav_panel("About", p("Coming next."))
)

# Server
server <- function(input, output, session) {
  output$overview_plot <- renderPlotly({
    d <- by_year |>
      mutate(
        highlight   = factor(ifelse(year == 2007, "2007", "Other"), levels = c("Other", "2007")),
        finish_time = to_time(mean_sec),
        label       = paste0(year, ": ", round(temp_f), "°F, average ", fmt_hms(mean_sec))
      )
    fit <- lm(mean_sec ~ temp_f, data = d)
    line <- data.frame(temp_f = range(d$temp_f))
    line$finish_time <- to_time(predict(fit, line))
    
    plot_ly() |>
      add_markers(data = d, x = ~temp_f, y = ~finish_time, color = ~highlight,
                  colors = c("#41B6E6", "#E4002B"), text = ~label, hoverinfo = "text",
                  marker = list(size = 10)) |>
      add_lines(data = line, x = ~temp_f, y = ~finish_time,
                line = list(color = "#003C68"), hoverinfo = "skip") |>
      layout(
        xaxis = list(title = "Average temperature, 7am–3pm (°F)"),
        yaxis = list(title = "Average finish time", tickformat = "%-H:%M"),
        showlegend = FALSE
      ) |>
      config(displayModeBar = FALSE) # hides the plotly toolbar (a baseline issue)
  })
}

shinyApp(ui, server)