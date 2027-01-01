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
fmt_ms <- function(min, sign = TRUE) {
  s <- round(abs(min) * 60)
  prefix <- ifelse(min < 0, "-", ifelse(sign, "+", ""))
  sprintf("%s%d:%02d", prefix, s %/% 60, s %% 60) # 6.6 -> "+6:36"
}
fmt_half <- function(min) {
  half <- round(min*2) / 2
  paste0(floor(half), ifelse(half %% 1 == 0.5, "½", ""))
}

to_time <- function(sec) as.POSIXct(sec, origin = "1970-01-01", tz = "UTC") # lets plotly show h:mm axes

headline <- filter(model_results, model == "All races")
all_pct  <- filter(model_results, model == "By group", group == "All")

hottest  <- slice_max(by_year, temp_f, n = 1)
no2007   <- filter(model_results, model == "Without 2007")

group_labels <- c("Top 1%" = "Top 1%", "Q1" = "Q1 (fastest 25%)", "Q2" = "Q2", "Q3" = "Q3", "Q4" = "Q4 (slowest 25%)", "Men" = "Men", "Women" = "Women", "All" = "All runners")
by_group <- model_results |>
  filter(model == "By group") |>
  mutate(label = unname(group_labels[group])) |>
  arrange(match(group, names(group_labels)))

extra_labels <- c(dew_point_f = "Dew point (humidity)", wind_mph = "Average wind",
                  gust_max_mph = "Max wind gust", cloud_pct = "Cloud cover",
                  sun_wm2 = "Sunshine", precip_in = "Rain")
extras <- weather_extras |> transmute(label = unname(extra_labels[variable]), estimate = min_per_sd, lo, hi)

weather_vars <- c("Temperature (°F)" = "temp_f", "Feels-like (°F)" = "feels_like_f",
                  "Dew point (°F)" = "dew_point_f", "Humidity (%)" = "humidity_pct",
                  "Wind (mph)" = "wind_mph")
var_units <- c(temp_f = "°F", feels_like_f = "°F", dew_point_f = "°F",
               humidity_pct = " points of humidity", wind_mph = " mph")

# Dot-and-range chart: one row per item, estimate with its 95% CI
dot_range <- function(d, xlab) {
  plot_ly(d, x = ~estimate, y = ~label, type = "scatter", mode = "markers",
          marker = list(size = 10, color = "#003C68"),
          error_x = list(type = "data", symmetric = FALSE,
                         array = d$hi - d$estimate, arrayminus = d$estimate - d$lo,
                         color = "#41B6E6", thickness = 3, width = 0),
          text = sprintf("%s: %.1f (95%% CI %.1f to %.1f)", d$label, d$estimate, d$lo, d$hi),
          hoverinfo = "text") |>
    layout(xaxis = list(title = xlab, zeroline = TRUE, zerolinecolor = "#E4002B", rangemode = "tozero"),
           yaxis = list(title = "", categoryorder = "array", categoryarray = rev(d$label))) |>
    config(displayModeBar = FALSE)
}

# Theme: colors and fonts from DESIGN.md
theme <- bs_theme(
  version = 5,
  bg = "#F5F8FB", fg = "#1B2A3A",
  primary = "#003C68", secondary = "#41B6E6", danger = "#E4002B",
  heading_font = font_google("Barlow Condensed", local = FALSE), # local = FALSE: browser loads fonts, faster start
  base_font = font_google("Source Sans 3", local = FALSE),
  "card-bg" = "#FFFFFF" # white cards on the light blue page
) |>
  bs_add_rules("
    .tab-content { max-width: 1200px; margin: 0 auto; }
    .bslib-value-box .value-box-value { font-size: 2.4rem; }

    /* 1. Navbar title */
    .navbar-brand { font-family: 'Barlow Condensed'; font-weight: 700; font-size: 1.4rem; letter-spacing: 0.5px; }

    /* 2. Eyebrow */
    .eyebrow { font-size: 0.85rem; font-weight: 700; letter-spacing: 2px; color: #41B6E6; margin-bottom: 0.5rem; }

    /* 3. Phone menu on the right */
    @media (max-width: 991.98px) {
      .navbar-nav { align-items: flex-end; }
    }

    /* 4. Navy band */
    .hero { background-color: #003C68; color: #FFFFFF; padding: 3rem 2.5rem 4.5rem; border-radius: 12px; margin-bottom: -2.5rem; }
    .hero h2 { color: #FFFFFF; font-size: 2.8rem; font-weight: 700; }
    .hero .text-muted { color: rgba(255, 255, 255, 0.75) !important; }
    .hero + .bslib-grid { position: relative; padding: 0 1.5rem; }

    /* 5. Flag touches */
    .navbar { border-top: 4px solid #41B6E6; }
    .hero + .bslib-grid .bslib-value-box .value-box-title { text-transform: uppercase; font-size: 0.8rem; font-weight: 600; letter-spacing: 1px; }
    .hero + .bslib-grid .bslib-value-box .value-box-title::before { content: '\\2736  '; color: #E4002B; }
  ")

# UI
ui <- page_navbar(
  title = tags$span(
    tags$img(src = "chicago-flag.svg", height = "22px", alt = "", style = "margin-right: 8px;"), "CHICAGO MARATHON WEATHER"),
  id = "nav",
  theme = theme,
  fillable = FALSE,
  footer = tags$footer(
    class = "text-center text-muted small py-4",
    "Built by Miles Maloney · ",
    tags$a("GitHub", href = "https://github.com/mmalo5/chicago-marathon-weather"), " · ",
    tags$a("LinkedIn", href = "https://www.linkedin.com/in/miles-maloney-586556284"),
    " · Data: Kaggle (V. Ramos), Marathon Handbook, Open-Meteo"
  ),
  header = tags$script(HTML("
    $(document).on('click', '.navbar-collapse .nav-link', function() {
      var menu = document.querySelector('.navbar-collapse.show');
      if (menu) bootstrap.Collapse.getOrCreateInstance(menu).hide();
    });
  ")),
  nav_spacer(), # pushes the tabs to the right
  nav_panel(
    "Overview",
    div(
      class = "hero",
      p(class = "eyebrow", "26 RACES • 2000-2026 • 930,000+ FINISHERS"),
      h2("How much does heat slow down Chicago Marathon runners?"),
      p(paste0("About ", fmt_half(headline$estimate), " minutes for every 10°F warmer for a typical runner. I matched 26 races from Kaggle to hourly race-day weather to measure it.")),
      p(class = "small text-muted", "I combined about 930,000 Chicago Marathon finish times from 2000-2026 with hourly weather on race day to determine how temperature, humidity, wind and rain relate to how fast people run."),  
      p(class = "small text-muted", "Heat was the most important factor. In 2007, temperatures around 88°F made organizers stop the race early."), 
      div(
        class = "d-flex gap-2",
        actionButton("go_explore", "Explore the data", class = "btn-danger"),
        actionButton("go_findings", "See the findings", class = "btn-light")
      )
    ),
    layout_columns(
      fill = FALSE,
      value_box(
        title = "Per 10°F warmer",
        value = paste0("+", fmt_half(headline$estimate), " min"),
        sprintf("Likely between %.0f and %.0f minutes", headline$lo, headline$hi)
      ),
      value_box(
        title = "Slower per 10°F",
        value = sprintf("%.1f%%", all_pct$estimate),
        "Similar across most runner groups"
      ),
      value_box(
        title = "Hottest race",
        value = sprintf("%.0f°F", hottest$temp_f),
        sprintf("%d, stopped early for heat", hottest$year)
      ),
      value_box(
        title = "Race days analyzed",
        value = nrow(by_year),
        "2000-2026 (no race in 2020)"
      )
    ),
    card(
      card_header("Warmer race days, slower finishes"),
      plotlyOutput("overview_plot")
    )
  ),
  nav_panel(
    "Explore",
    layout_sidebar(
      sidebar = sidebar(
        title = "Controls & Filters",
        selectInput("x_var", "Weather variable:", choices = weather_vars),
        selectInput("group", "Runner group:",
                    choices = setNames(names(group_labels), group_labels), selected = "All"),
        sliderInput("years", "Year range:", min = 2000, max = 2026, value = c(2000, 2026), sep = ""),
        checkboxInput("include_2007", "Include 2007 (stopped early for heat)", value = TRUE),
        p(class = "small text-muted", "Runner groups cover 2000-2025; 2026 has race totals only."),
        p(class = "small text-muted", "One variable at a time. Humidity rises with temperature, so check Findings for each factor's effect beyond temperature.")
      ),
      uiOutput("explore_summary"),
      layout_columns(
        fill = FALSE,
        col_widths = breakpoints(sm = 12, lg = 4),
        value_box(title = "Races shown", value = textOutput("n_races")),
        value_box(title = "Average finish", value = textOutput("avg_finish")),
        value_box(title = "R²", value = textOutput("r_squared"))
      ),
      card(card_header("Finish time vs. weather"), plotlyOutput("explore_plot", height = "350px")),
      card(
        card_header("Race-day conditions"),
        DTOutput("conditions_table"),
        card_footer(downloadButton("download_conditions", "Download CSV"))
      )
    )
  ),
  nav_panel(
    "Findings",
    h2("Heat slows almost every runner by about the same share"),
    p(sprintf(paste("Across %d Chicago Marathons, each 10°F warmer race day was associated with",
                    "average finish times about %s (min:sec) slower (95%% CI: %s to %s).",
                    "Without 2007, the hottest race, it's %s (%s to %s), still clearly above zero."),
              nrow(by_year),
              fmt_ms(headline$estimate, FALSE), fmt_ms(headline$lo, FALSE), fmt_ms(headline$hi, FALSE),
              fmt_ms(no2007$estimate, FALSE), fmt_ms(no2007$lo, FALSE), fmt_ms(no2007$hi, FALSE))),
    card(
      card_header("% slower per 10°F, by runner group"),
      plotlyOutput("group_plot", height = "300px"),
      card_footer("Dots are estimates, lines are 95% CIs. Runner groups use 2000-2025.")
    ),
    card(
      card_header("What about humidity, wind and sun?"),
      plotlyOutput("extras_plot", height = "300px"),
      card_footer("Minutes per typical change, tested alongside temperature. All intervals cross zero.")
    ),
    card(
      card_header("Limitations"),
      tags$ul(
        tags$li("Only 26 races, so the estimates have wide intervals."),
        tags$li("2007 was stopped early, so some of its slowest runners are missing."),
        tags$li("Observational data: heat is associated with slower times, not proven to cause them.")
      )
    )
  ),
  nav_panel(
    "About",
    layout_columns(
      col_widths = c(12, 7, 5),
      card(
        card_header("Why I built this"),
        p("I was born and raised in Chicago and I'm an avid runner, so I know how much weather can affect a race. I've never run the marathon, but I've cheered on runners since I was a kid and have volunteered at and watched many races. The route goes right past my high school, where my teammates and I cheered on our coach as he ran it."),
        p("In 2007, temperatures climbed toward 88°F mid-race and organizers stopped the race early. The 7am-3pm average was 79°F. Many runners suffered heat illness and one runner died. That race is the hottest in this data and is handled separately in the analysis.")
      ),
      card(
        card_header("How I measured it"),
        p("For each race since 2000 (no 2020 race), I averaged hourly Grant Park weather from 7am to 3pm and summarized ≈930,000 finish times. A linear regression of average finish time on temperature gives the headline effect with a 95% confidence interval, which holds up when controlling for year and when dropping 2007. For each runner group, I modeled log finish time so that effects are percentages, then I tested to see what differences there are between the groups. The other weather factors (humidity, wind, gusts, cloud cover, sun and rain) added no significant effect after accounting for temperature."),
        p("Author: Miles Maloney. Built with: R, Shiny, bslib, DT, plotly.")
      ),
      card(
        card_header("Data sources"),
        tags$ul(
          tags$li(tags$a(href = "https://www.kaggle.com/datasets/ramostherunning/chicago-marathon-2000-2025", target = "_blank", "Chicago Marathon 2000-2025"), " by Victor Ramos, Kaggle (ODbL)"),
          tags$li(tags$a(href = "https://marathonhandbook.com/chicago-marathon-by-the-numbers/", target = "_blank", "2026 race totals"), " from Marathon Handbook (unofficial), checked against the ",
                  tags$a(href = "https://results.chicagomarathon.com/2026/", target = "_blank", "official results")),
          tags$li(tags$a(href = "https://open-meteo.com/", target = "_blank", "Open-Meteo"), " historical weather API (CC BY 4.0)")
        ),
        card_header("Code and notes"),
        tags$ul(
          tags$li(tags$a(href = "https://github.com/mmalo5/chicago-marathon-weather", target = "_blank", "GitHub repository")),
          tags$li(tags$a(href = "https://github.com/mmalo5/chicago-marathon-weather/blob/main/NOTES.md", target = "_blank", "Validation and analysis notes"))
        )
      )
    )
  )
)

# Server
server <- function(input, output, session) {
  observeEvent(input$go_explore, nav_select("nav", "Explore"))
  observeEvent(input$go_findings, nav_select("nav", "Findings"))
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
      add_annotations(data = filter(d, year == 2007), x = ~temp_f, y = ~finish_time,
                      text = "2007: stopped early for heat", showarrow = TRUE,
                      ax = -70, ay = -30, font = list(color = "#E4002B")) |>
      layout(
        xaxis = list(title = "Average temperature, 7am-3pm (°F)"),
        yaxis = list(title = "Average finish time", tickformat = "%-H:%M"),
        showlegend = FALSE
      ) |>
      config(displayModeBar = FALSE) # hides the plotly toolbar (a baseline issue)
  })
  
  output$group_plot  <- renderPlotly(dot_range(by_group, "% slower per 10°F"))
  output$extras_plot <- renderPlotly(dot_range(extras, "Minutes per typical change (1 SD)"))
  
  # Explore: filtered data, recalculated whenever a control changes
  explore_data <- reactive({
    src <- if (input$group == "All") by_year else filter(by_year_group, group == input$group)
    d <- src |> filter(year >= input$years[1], year <= input$years[2]) # by_year includes 2026
    if (!input$include_2007) d <- filter(d, year != 2007)
    d
  })
  
  explore_fit <- reactive({
    d <- explore_data()
    validate(need(nrow(d) >= 5, "Pick a wider year range: a trend line needs at least 5 races."))
    lm(reformulate(input$x_var, response = "mean_sec"), data = d)
  })
  
  output$explore_summary <- renderUI({
    fit <- explore_fit()
    d   <- explore_data()
    b   <- coef(fit)[input$x_var] * 10 / 60
    ci  <- confint(fit)[input$x_var, ] * 10 / 60
    note <- if (ci[1] < 0 && ci[2] > 0) " The interval includes zero, so this can't be told apart from no effect." else ""
    p(class = "lead", sprintf(
      "%s, %d-%d: each 10%s more changes average finish time by %s min:sec (95%% CI %s to %s).%s",
      group_labels[[input$group]], min(d$year), max(d$year), var_units[[input$x_var]],
      fmt_ms(b), fmt_ms(ci[1], FALSE), fmt_ms(ci[2], FALSE), note))
  })
  
  output$n_races    <- renderText(nrow(explore_data()))
  output$avg_finish <- renderText(fmt_hms(mean(explore_data()$mean_sec)))
  output$r_squared  <- renderText(sprintf("%.2f", summary(explore_fit())$r.squared))
  
  output$explore_plot <- renderPlotly({
    d   <- explore_data()
    fit <- explore_fit()
    x   <- input$x_var
    d$x <- d[[x]]
    d$finish_time <- to_time(d$mean_sec)
    d$label <- sprintf("%d: %.0f, average %s", d$year, d$x, fmt_hms(d$mean_sec))
    line <- data.frame(range(d$x))
    names(line) <- x
    line$finish_time <- to_time(predict(fit, line))
    
    plot_ly() |>
      add_markers(data = d, x = ~x, y = ~finish_time, text = ~label, hoverinfo = "text",
                  marker = list(size = 10, color = "#41B6E6")) |>
      add_lines(x = line[[x]], y = line$finish_time, line = list(color = "#003C68"), hoverinfo = "skip") |>
      layout(xaxis = list(title = names(weather_vars)[weather_vars == x]),
             yaxis = list(title = "Average finish time", tickformat = "%-H:%M"),
             showlegend = FALSE) |>
      config(displayModeBar = FALSE)
  })
  
  # Conditions table: one row per race, same year and 2007 filters
  conditions <- reactive({
    d <- by_year |> filter(year >= input$years[1], year <= input$years[2])
    if (!input$include_2007) d <- filter(d, year != 2007)
    d |> transmute(
      Year = year, Finishers = finishers, `Average finish` = fmt_hms(mean_sec),
      `Temp (°F)` = round(temp_f), `Feels like (°F)` = round(feels_like_f),
      `Dew point (°F)` = round(dew_point_f), `Humidity (%)` = round(humidity_pct),
      `Wind (mph)` = round(wind_mph, 1), `Rain (in)` = round(precip_in, 2)
    )
  })
  
  output$conditions_table <- renderDT(datatable(conditions(), rownames = FALSE, options = list(pageLength = 10)) |> formatRound("Finishers", digits = 0))
  
  output$download_conditions <- downloadHandler(
    filename = function() "chicago-marathon-conditions.csv",
    content  = function(file) write_csv(conditions(), file)
  )
}

shinyApp(ui, server)