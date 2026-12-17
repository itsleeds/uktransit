#!/usr/bin/env Rscript
# Generate publication-grade hero figure for uktransit README and pkgdown website.
# Reads from /data/silver/uktransit/uktransit.duckdb via the DuckDB CLI into temp CSVs.

suppressPackageStartupMessages({
  library(ggplot2)
  library(patchwork)
  library(sf)
})

db_path <- Sys.getenv("UKTRANSIT_DUCKDB", "/data/silver/uktransit/uktransit.duckdb")
if (!file.exists(db_path)) {
  stop("DuckDB database not found at: ", db_path)
}

duckdb_bin <- Sys.which("duckdb")
if (!nzchar(duckdb_bin) && file.exists("/home/rbn/bin/duckdb")) {
  duckdb_bin <- "/home/rbn/bin/duckdb"
}
if (!nzchar(duckdb_bin)) {
  stop("duckdb CLI binary not found")
}

export_query <- function(sql, out_csv) {
  sql_clean <- gsub("\n", " ", sql)
  cmd <- sprintf(
    "%s -light-mode -readonly -csv %s -c %s > %s",
    shQuote(duckdb_bin),
    shQuote(db_path),
    shQuote(sql_clean),
    shQuote(out_csv)
  )
  status <- system(cmd)
  if (status != 0L) stop("DuckDB query failed with exit code ", status)
  utils::read.csv(out_csv, stringsAsFactors = FALSE)
}

tmp_dir <- tempfile("uktransit_fig_")
dir.create(tmp_dir, recursive = TRUE)
on.exit(unlink(tmp_dir, recursive = TRUE), add = TRUE)

# 1. Query geolocated stops (417,468 of 451,564 stops across GB + NI)
stops <- export_query(
  "SELECT stop_mode, lon, lat
   FROM gb_stops_master
   WHERE lon BETWEEN -9.0 AND 3.0
     AND lat BETWEEN 49.0 AND 61.0;",
  file.path(tmp_dir, "stops.csv")
)

# 2. Query stop totals across all 451,564 records by mode
mode_counts <- export_query(
  "SELECT
     CASE
       WHEN stop_mode = 'bus_coach' THEN 'Bus & Coach'
       WHEN stop_mode = 'rail' THEN 'National Rail'
       WHEN stop_mode = 'metro_tram' THEN 'Metro & Tram'
       WHEN stop_mode = 'ferry' THEN 'Ferry Terminals'
       WHEN stop_mode = 'taxi' THEN 'Taxi / DRT'
       ELSE 'Air & Other'
     END AS mode_label,
     COUNT(*) AS n_stops
   FROM gb_stops_master
   GROUP BY 1
   ORDER BY 2 DESC;",
  file.path(tmp_dir, "mode_counts.csv")
)

# 3. Query 75+ year GB annual ridership series (1950 to 2025/26)
demand_raw <- export_query(
  "SELECT
     CASE
       WHEN mode IN ('Local Bus', 'Local bus services') THEN 'GB Local Bus'
       WHEN mode = 'National Rail' THEN 'National Rail'
       WHEN mode = 'London Underground' THEN 'London Underground'
     END AS series,
     year_start,
     value / 1000.0 AS journeys_bn
   FROM uk_public_transport_longitudinal_1950_2026
   WHERE geography = 'Great Britain'
     AND metric = 'passenger_journeys'
     AND (
       (mode = 'Local bus services' AND source_table = 'TSGB0102' AND year_start BETWEEN 1950 AND 1984)
       OR (mode = 'Local Bus' AND source_table = 'BUS01a_hist' AND year_start BETWEEN 1985 AND 2003)
       OR (mode = 'Local Bus' AND source_table = 'BUS01a' AND year_start >= 2004)
       OR (mode = 'National Rail' AND source_table = 'Table 1220' AND year_start >= 1950)
       OR (mode = 'London Underground' AND source_table IN ('TSGB0102', 'LRT0101') AND year_start >= 1950)
     )
   ORDER BY series, year_start;",
  file.path(tmp_dir, "demand.csv")
)

# Project stop coordinates from WGS84 to British National Grid (EPSG:27700, km)
bng <- sf::sf_project(
  from = "EPSG:4326",
  to = "EPSG:27700",
  pts = as.matrix(stops[, c("lon", "lat")])
)
stops$x <- bng[, 1] / 1000
stops$y <- bng[, 2] / 1000

bus_stops   <- stops[stops$stop_mode == "bus_coach", ]
metro_stops <- stops[stops$stop_mode == "metro_tram", ]
ferry_stops <- stops[stops$stop_mode == "ferry", ]
rail_stops  <- stops[stops$stop_mode == "rail", ]

# Major UK transport hubs positioned in open coastal/low-density space
hubs <- data.frame(
  city = c("London", "Birmingham", "Manchester", "Leeds", "Cardiff", "Edinburgh", "Glasgow", "Belfast"),
  lon  = c(-0.1276, -1.8904, -2.2426, -1.5491, -3.1791, -3.1883, -4.2518, -5.9301),
  lat  = c(51.5072, 52.4862, 53.4808, 53.8008, 51.4816, 55.9533, 55.8642, 54.5973),
  dx   = c(96, -135, -108, 86, -86, 86, -98, -76),
  dy   = c(22, -8, 18, 22, -26, 22, 14, 24),
  stringsAsFactors = FALSE
)
hub_bng <- sf::sf_project("EPSG:4326", "EPSG:27700", as.matrix(hubs[, c("lon", "lat")]))
hubs$x <- hub_bng[, 1] / 1000
hubs$y <- hub_bng[, 2] / 1000
hubs$lx <- hubs$x + hubs$dx
hubs$ly <- hubs$y + hubs$dy

# Cohesive transit palette anchored on pkgdown primary (#0f4c5c)
col_bus   <- "#2a6f82"
col_rail  <- "#d1495b"
col_metro <- "#edae49"
col_ferry <- "#1d4e89"
col_ink   <- "#18222d"
col_muted <- "#5b6770"
col_grid  <- "#e6eaef"

base_family <- "Lato"

# Compact legend data inside Panel A (top-left open Atlantic area)
map_key <- data.frame(
  x = rep(18, 4),
  y = c(1155, 1112, 1069, 1026),
  label = c("National Rail", "Metro & Tram", "Ferry Terminals", "Bus & Coach"),
  col = c(col_rail, col_metro, col_ferry, col_bus),
  stringsAsFactors = FALSE
)

# Panel A: Spatial Stop Coverage Map (EPSG:27700, km)
p_map <- ggplot() +
  geom_point(
    data = bus_stops,
    aes(x = x, y = y),
    color = col_bus, size = 0.06, alpha = 0.16, shape = 16
  ) +
  geom_point(
    data = ferry_stops,
    aes(x = x, y = y),
    color = col_ferry, size = 0.65, alpha = 0.88, shape = 16
  ) +
  geom_point(
    data = metro_stops,
    aes(x = x, y = y),
    color = col_metro, size = 0.48, alpha = 0.88, shape = 16
  ) +
  geom_point(
    data = rail_stops,
    aes(x = x, y = y),
    color = col_rail, size = 0.44, alpha = 0.85, shape = 16
  ) +
  geom_segment(
    data = hubs,
    aes(x = x, y = y, xend = lx, yend = ly),
    color = col_ink, linewidth = 0.35, alpha = 0.78
  ) +
  geom_point(
    data = hubs,
    aes(x = x, y = y),
    color = "#ffffff", fill = col_ink, shape = 21, size = 2.0, stroke = 0.55
  ) +
  geom_label(
    data = hubs,
    aes(x = lx, y = ly, label = city),
    family = base_family, fontface = "bold", size = 2.85,
    color = col_ink, fill = alpha("#ffffff", 0.90),
    linewidth = 0, label.padding = unit(0.14, "lines")
  ) +
  geom_point(
    data = map_key,
    aes(x = x, y = y),
    color = map_key$col, size = 2.1, shape = 16
  ) +
  geom_text(
    data = map_key,
    aes(x = x + 16, y = y, label = label),
    hjust = 0, vjust = 0.5, family = base_family, fontface = "bold",
    size = 2.7, color = col_ink
  ) +
  coord_fixed(xlim = c(-15, 705), ylim = c(-5, 1230), expand = FALSE) +
  labs(
    title = "A. UK Public Transport Stop Network",
    subtitle = "417,468 geolocated stops across GB (NaPTAN) & NI (OpenDataNI)"
  ) +
  theme_void(base_family = base_family) +
  theme(
    plot.title = element_text(face = "bold", size = 11.8, color = col_ink, margin = margin(b = 2)),
    plot.subtitle = element_text(size = 8.9, color = col_muted, margin = margin(b = 8)),
    plot.background = element_rect(fill = "#f8fafc", color = "#e2e8f0", linewidth = 0.5),
    plot.margin = margin(10, 10, 10, 10)
  )

# Panel B: 75+ Years of UK Public Transport Demand (1950-2025/26)
# Break London Underground across its 1985-1999 TSGB->LRT reporting gap
demand_raw$seg <- ifelse(
  demand_raw$series == "London Underground" & demand_raw$year_start >= 2000,
  "LU_modern",
  demand_raw$series
)

series_cols <- c(
  "GB Local Bus" = "#0f4c5c",
  "National Rail" = col_rail,
  "London Underground" = "#d98218"
)

end_pts <- do.call(rbind, lapply(split(demand_raw, demand_raw$series), function(d) {
  d[which.max(d$year_start), ]
}))
end_pts$label_txt <- sprintf(
  "%s  %.2fB",
  c("GB Local Bus" = "Local Bus", "National Rail" = "National Rail", "London Underground" = "Underground")[end_pts$series],
  end_pts$journeys_bn
)
end_pts$y_nudge <- c("GB Local Bus" = 0.0, "National Rail" = 0.25, "London Underground" = -0.35)[end_pts$series]

p_demand <- ggplot(demand_raw, aes(x = year_start, y = journeys_bn, color = series, group = seg)) +
  annotate(
    "rect", xmin = 2019.5, xmax = 2021.5, ymin = 0, ymax = 14.2,
    fill = "#e2e8f0", alpha = 0.6
  ) +
  geom_line(linewidth = 1.0, lineend = "round") +
  geom_point(data = end_pts, aes(x = year_start, y = journeys_bn), size = 2.1) +
  geom_text(
    data = end_pts,
    aes(x = year_start + 1.5, y = journeys_bn + y_nudge, label = label_txt, color = series),
    hjust = 0, vjust = 0.5, size = 2.9, fontface = "bold", family = base_family,
    show.legend = FALSE
  ) +
  annotate(
    "text", x = 2016.8, y = 10.7, label = "COVID-19\n2020/21 shock",
    hjust = 1, vjust = 0.5, size = 2.75, color = col_muted, family = base_family,
    lineheight = 0.95
  ) +
  annotate(
    "segment", x = 2017.2, xend = 2019.8, y = 10.3, yend = 8.4,
    color = col_muted, linewidth = 0.35,
    arrow = arrow(length = unit(0.11, "cm"), type = "closed")
  ) +
  annotate(
    "text", x = 1992, y = 1.25, label = "1985–99\nLU gap",
    hjust = 0.5, vjust = 0, size = 2.45, color = "#94a3b8", family = base_family,
    lineheight = 0.92
  ) +
  scale_color_manual(values = series_cols, guide = "none") +
  scale_x_continuous(
    breaks = c(1950, 1965, 1980, 1995, 2010, 2025),
    limits = c(1950, 2049),
    expand = c(0.01, 0)
  ) +
  scale_y_continuous(
    breaks = seq(0, 14, by = 2),
    limits = c(0, 14.3),
    labels = function(x) ifelse(x == 0, "0", paste0(x, "B")),
    expand = c(0.01, 0)
  ) +
  labs(
    title = "B. 75+ Years of Great Britain Public Transport Demand",
    subtitle = "Annual passenger journeys (billions), 1950 to 2025/26 (DfT BUS01, TSGB, LRT01 & ORR Table 1220)",
    x = NULL, y = NULL
  ) +
  theme_minimal(base_family = base_family, base_size = 10) +
  theme(
    plot.title = element_text(face = "bold", size = 11.8, color = col_ink, margin = margin(b = 2)),
    plot.subtitle = element_text(size = 8.6, color = col_muted, margin = margin(b = 8)),
    panel.grid.major.x = element_blank(),
    panel.grid.minor = element_blank(),
    panel.grid.major.y = element_line(color = col_grid, linewidth = 0.45),
    axis.text = element_text(color = col_muted, size = 8.7),
    axis.ticks.x = element_line(color = "#cbd5e1", linewidth = 0.4),
    plot.background = element_rect(fill = "#ffffff", color = NA),
    plot.margin = margin(6, 8, 8, 8)
  )

# Panel C: Modal Composition of All 451,564 Stops in gb_stops_master
mode_counts$pct <- 100 * mode_counts$n_stops / sum(mode_counts$n_stops)
mode_counts$bar_label <- ifelse(
  mode_counts$pct >= 0.1,
  sprintf("%s (%.1f%%)", format(mode_counts$n_stops, big.mark = ","), mode_counts$pct),
  sprintf("%s (<0.1%%)", format(mode_counts$n_stops, big.mark = ","))
)
mode_counts$mode_label <- factor(mode_counts$mode_label, levels = rev(mode_counts$mode_label))

mode_cols <- c(
  "Bus & Coach"     = col_bus,
  "National Rail"   = col_rail,
  "Metro & Tram"    = col_metro,
  "Ferry Terminals" = col_ferry,
  "Taxi / DRT"      = "#64748b",
  "Air & Other"     = "#94a3b8"
)

p_modes <- ggplot(mode_counts, aes(x = n_stops, y = mode_label, fill = mode_label)) +
  geom_col(width = 0.62, show.legend = FALSE) +
  geom_text(
    aes(label = bar_label),
    hjust = -0.06, size = 2.9, fontface = "bold", color = col_ink, family = base_family
  ) +
  scale_fill_manual(values = mode_cols) +
  scale_x_log10(
    breaks = c(100, 1000, 10000, 100000, 1000000),
    labels = c("100", "1,000", "10,000", "100,000", "1M"),
    limits = c(1, 25000000),
    expand = c(0, 0)
  ) +
  labs(
    title = "C. Master Stop Registry by Transport Mode",
    subtitle = "All 451,564 unified stops in uktransit Silver DB (log10 scale)",
    x = NULL, y = NULL
  ) +
  theme_minimal(base_family = base_family, base_size = 10) +
  theme(
    plot.title = element_text(face = "bold", size = 11.8, color = col_ink, margin = margin(b = 2)),
    plot.subtitle = element_text(size = 8.6, color = col_muted, margin = margin(b = 6)),
    panel.grid.major.y = element_blank(),
    panel.grid.minor = element_blank(),
    panel.grid.major.x = element_line(color = col_grid, linewidth = 0.45),
    axis.text.y = element_text(color = col_ink, face = "bold", size = 8.9),
    axis.text.x = element_text(color = col_muted, size = 8.4),
    plot.background = element_rect(fill = "#ffffff", color = NA),
    plot.margin = margin(6, 8, 2, 8)
  )

# Assemble 2-column layout (Left map + Right stacked demand & modal registry)
combined <- (p_map | (p_demand / p_modes + plot_layout(heights = c(1.38, 1.0)))) +
  plot_layout(widths = c(1.02, 1.38)) +
  plot_annotation(
    title = "uktransit: UK Public Transport Stop Coverage & 75-Year Ridership Trends",
    subtitle = "Unified stop registry (451,564 GB & NI stops) and harmonised historical passenger demand (1950–2025/26)",
    caption = "Source: uktransit Silver DuckDB (DfT NaPTAN, NPTG, BUS01, TSGB, LRT01; ORR Table 1220; OpenDataNI Translink) | SCRAPE project",
    theme = theme(
      plot.title = element_text(family = base_family, face = "bold", size = 15.0, color = col_ink, margin = margin(b = 3)),
      plot.subtitle = element_text(family = base_family, size = 9.9, color = col_muted, margin = margin(b = 10)),
      plot.caption = element_text(family = base_family, size = 8.0, color = "#64748b", hjust = 0, margin = margin(t = 8)),
      plot.background = element_rect(fill = "#ffffff", color = NA),
      plot.margin = margin(12, 14, 10, 14)
    )
  )

out_dir <- "man/figures"
if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
out_file <- file.path(out_dir, "uktransit-overview.png")

ggsave(
  filename = out_file,
  plot = combined,
  width = 12.4,
  height = 7.2,
  dpi = 165,
  bg = "#ffffff"
)

message("Saved: ", out_file, " (", round(file.info(out_file)$size / 1024, 1), " KB)")
