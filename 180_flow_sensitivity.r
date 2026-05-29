# ------------------------------------------------------------------------------
# Flow-specific checks and sensitivity indicators
# ------------------------------------------------------------------------------

library(data.table)

in_file <- file.path("data", "derived", "comtrade_hs2404_dynamics_long.rds")
producer_lit_file <- file.path("config", "snp_producer_countries_literature.csv")
production_file <- file.path("config", "snp_production_data.csv")
out_dir <- file.path("data", "derived")

# Use the long dynamics table with all four Comtrade flows.
if (!file.exists(in_file)) {
  stop("Run 160_dynamics.r first. Missing: ", in_file)
}

dynamics <- readRDS(in_file)
period_tag <- sprintf("%s_%s", min(dynamics$year, na.rm = TRUE), max(dynamics$year, na.rm = TRUE))

# Validate fields needed to separate flows and build sensitivity indicators.
required_cols <- c(
  "reporter_code", "reporter_iso", "reporter_desc", "year", "flow_code",
  "flow_desc", "proxy", "proxy_codes", "value_usd", "value_usd_real_2022",
  "index_2022_100", "real_index_2022_100", "code_coverage"
)
missing_cols <- setdiff(required_cols, names(dynamics))
if (length(missing_cols)) {
  stop("Missing required columns in input: ", paste(missing_cols, collapse = ", "))
}

# Keep the flow-level value fields needed for reshaping.
flow_values <- dynamics[, .(
  reporter_code,
  reporter_iso,
  reporter_desc,
  year,
  proxy,
  proxy_codes,
  flow_code,
  value_usd,
  value_usd_real_2022,
  code_coverage,
  n_warning_rows,
  n_unit_value_outlier_rows,
  usd_cpi_adjustment_status
)]

# Reshape flow codes into separate import/export/re-import/re-export columns.
value_wide <- dcast(
  flow_values,
  reporter_code + reporter_iso + reporter_desc + year + proxy + proxy_codes ~ flow_code,
  value.var = c("value_usd", "value_usd_real_2022", "code_coverage"),
  fill = NA_real_
)

# Ensure all expected flow columns exist even when a flow is absent in the data.
for (col in c(
  "value_usd_M", "value_usd_X", "value_usd_RM", "value_usd_RX",
  "value_usd_real_2022_M", "value_usd_real_2022_X",
  "value_usd_real_2022_RM", "value_usd_real_2022_RX"
)) {
  if (!col %in% names(value_wide)) value_wide[, (col) := NA_real_]
}

# Rename flow-code columns into semantic indicators.
value_wide[, `:=`(
  import_value_usd = value_usd_M,
  export_value_usd = value_usd_X,
  re_import_value_usd = value_usd_RM,
  re_export_value_usd = value_usd_RX,
  import_value_usd_real_2022 = value_usd_real_2022_M,
  export_value_usd_real_2022 = value_usd_real_2022_X,
  re_import_value_usd_real_2022 = value_usd_real_2022_RM,
  re_export_value_usd_real_2022 = value_usd_real_2022_RX
)]

# Track which flows are observed and where missing re-exports are assumed zero.
value_wide[, `:=`(
  re_export_assumed_zero = !is.na(import_value_usd) & is.na(re_export_value_usd),
  has_import = !is.na(import_value_usd),
  has_re_export = !is.na(re_export_value_usd),
  has_export = !is.na(export_value_usd),
  has_re_import = !is.na(re_import_value_usd)
)]

# Build the net-import proxy by deducting re-exports from imports.
value_wide[, `:=`(
  net_import_value_usd = fifelse(
    has_import,
    import_value_usd - fifelse(is.na(re_export_value_usd), 0, re_export_value_usd),
    NA_real_
  ),
  net_import_value_usd_real_2022 = fifelse(
    has_import,
    import_value_usd_real_2022 - fifelse(is.na(re_export_value_usd_real_2022), 0, re_export_value_usd_real_2022),
    NA_real_
  )
)]

# Identify potential trade hubs where re-exports are large relative to imports.
value_wide[, `:=`(
  re_export_share_of_imports = fifelse(
    !is.na(import_value_usd) & import_value_usd > 0 & !is.na(re_export_value_usd),
    re_export_value_usd / import_value_usd,
    NA_real_
  )
)]
value_wide[, `:=`(
  net_import_negative = !is.na(net_import_value_usd) & net_import_value_usd < 0,
  trade_hub_flag = !is.na(re_export_share_of_imports) & re_export_share_of_imports >= 0.25
)]

# Read the production-data template and normalise column types.
production <- fread(production_file)
production_required_cols <- c(
  "reporter_iso", "year", "proxy", "production_value_usd",
  "production_value_usd_real_2022", "source_short", "source_url", "notes"
)
if (!all(production_required_cols %in% names(production))) {
  stop("Production file has invalid columns: ", production_file)
}
production[, `:=`(
  reporter_iso = as.character(reporter_iso),
  year = as.integer(year),
  proxy = as.character(proxy),
  production_value_usd = as.numeric(production_value_usd),
  production_value_usd_real_2022 = as.numeric(production_value_usd_real_2022),
  source_short = as.character(source_short),
  source_url = as.character(source_url),
  notes = as.character(notes)
)]

# If only nominal production values are supplied, deflate them to 2022 USD.
if (nrow(production)) {
  cpi_lookup <- unique(dynamics[, .(year, usd_cpi_deflator_to_base)])
  production <- merge(production, cpi_lookup, by = "year", all.x = TRUE)
  production[
    is.na(production_value_usd_real_2022) & !is.na(production_value_usd) & !is.na(usd_cpi_deflator_to_base),
    production_value_usd_real_2022 := production_value_usd / usd_cpi_deflator_to_base
  ]
}

# Attach optional domestic-production data to the country-year-proxy flow table.
value_wide <- merge(
  value_wide,
  production[, .(
    reporter_iso,
    year,
    proxy,
    production_value_usd,
    production_value_usd_real_2022,
    production_source_short = source_short,
    production_source_url = source_url,
    production_notes = notes
  )],
  by = c("reporter_iso", "year", "proxy"),
  all.x = TRUE
)

# Calculate apparent consumption where production data are available.
value_wide[, `:=`(
  apparent_consumption_value_usd = fifelse(
    !is.na(production_value_usd) & has_import,
    import_value_usd + production_value_usd -
      fifelse(is.na(export_value_usd), 0, export_value_usd) -
      fifelse(is.na(re_export_value_usd), 0, re_export_value_usd),
    NA_real_
  ),
  apparent_consumption_value_usd_real_2022 = fifelse(
    !is.na(production_value_usd_real_2022) & has_import,
    import_value_usd_real_2022 + production_value_usd_real_2022 -
      fifelse(is.na(export_value_usd_real_2022), 0, export_value_usd_real_2022) -
      fifelse(is.na(re_export_value_usd_real_2022), 0, re_export_value_usd_real_2022),
    NA_real_
  )
)]

# Stack main and sensitivity indicators into a single long table.
indicator_long <- rbindlist(list(
  value_wide[has_import == TRUE, .(
    reporter_code, reporter_iso, reporter_desc, year, proxy, proxy_codes,
    indicator = "import_based_availability",
    indicator_role = "main_market_availability_proxy",
    value_usd = import_value_usd,
    value_usd_real_2022 = import_value_usd_real_2022,
    note = "Reporter-side imports from World"
  )],
  value_wide[has_import == TRUE, .(
    reporter_code, reporter_iso, reporter_desc, year, proxy, proxy_codes,
    indicator = "net_import_availability",
    indicator_role = "sensitivity_market_availability_proxy",
    value_usd = net_import_value_usd,
    value_usd_real_2022 = net_import_value_usd_real_2022,
    note = "Imports minus re-exports; missing re-exports treated as zero"
  )],
  value_wide[has_export == TRUE, .(
    reporter_code, reporter_iso, reporter_desc, year, proxy, proxy_codes,
    indicator = "export_producer_signal",
    indicator_role = "producer_exporter_check",
    value_usd = export_value_usd,
    value_usd_real_2022 = export_value_usd_real_2022,
    note = "Reporter-side exports to World"
  )],
  value_wide[has_re_export == TRUE, .(
    reporter_code, reporter_iso, reporter_desc, year, proxy, proxy_codes,
    indicator = "re_export_hub_signal",
    indicator_role = "trade_hub_check",
    value_usd = re_export_value_usd,
    value_usd_real_2022 = re_export_value_usd_real_2022,
    note = "Reporter-side re-exports to World"
  )],
  value_wide[has_re_import == TRUE, .(
    reporter_code, reporter_iso, reporter_desc, year, proxy, proxy_codes,
    indicator = "re_import_signal",
    indicator_role = "secondary_flow_check",
    value_usd = re_import_value_usd,
    value_usd_real_2022 = re_import_value_usd_real_2022,
    note = "Reporter-side re-imports from World"
  )],
  value_wide[!is.na(apparent_consumption_value_usd), .(
    reporter_code, reporter_iso, reporter_desc, year, proxy, proxy_codes,
    indicator = "apparent_consumption_with_production",
    indicator_role = "production_augmented_market_size_proxy",
    value_usd = apparent_consumption_value_usd,
    value_usd_real_2022 = apparent_consumption_value_usd_real_2022,
    note = "Imports plus domestic production minus exports and re-exports"
  )]
), fill = TRUE)

setorder(indicator_long, year, reporter_iso, proxy, indicator)

# Compute log values, lags and year-on-year growth for each sensitivity indicator.
indicator_long[, `:=`(value_usd_log1p = NA_real_, value_usd_real_2022_log1p = NA_real_)]
indicator_long[!is.na(value_usd) & value_usd >= 0, value_usd_log1p := log1p(value_usd)]
indicator_long[!is.na(value_usd_real_2022) & value_usd_real_2022 >= 0, value_usd_real_2022_log1p := log1p(value_usd_real_2022)]
indicator_long[, `:=`(
  value_usd_lag = shift(value_usd),
  value_usd_real_2022_lag = shift(value_usd_real_2022)
), by = .(reporter_code, proxy, indicator)]
indicator_long[, `:=`(
  yoy_pct_change = fifelse(!is.na(value_usd_lag) & value_usd_lag > 0, value_usd / value_usd_lag - 1, NA_real_),
  real_yoy_pct_change = fifelse(
    !is.na(value_usd_real_2022_lag) & value_usd_real_2022_lag > 0,
    value_usd_real_2022 / value_usd_real_2022_lag - 1,
    NA_real_
  )
)]

# Attach 2022 bases and calculate nominal and real indices.
indicator_base <- indicator_long[year == 2022, .(
  reporter_code,
  proxy,
  indicator,
  value_usd_2022 = value_usd,
  value_usd_real_2022_base = value_usd_real_2022
)]
indicator_long <- merge(indicator_long, indicator_base, by = c("reporter_code", "proxy", "indicator"), all.x = TRUE)
indicator_long[, `:=`(
  index_2022_100 = fifelse(!is.na(value_usd_2022) & value_usd_2022 > 0, 100 * value_usd / value_usd_2022, NA_real_),
  real_index_2022_100 = fifelse(
    !is.na(value_usd_real_2022_base) & value_usd_real_2022_base > 0,
    100 * value_usd_real_2022 / value_usd_real_2022_base,
    NA_real_
  )
)]

# Rank exporter countries across all years as a producer/exporter signal.
exporter_rank_total <- indicator_long[
  indicator == "export_producer_signal",
  .(
    export_value_usd = sum(value_usd, na.rm = TRUE),
    export_value_usd_real_2022 = sum(value_usd_real_2022, na.rm = TRUE),
    years_with_exports = uniqueN(year)
  ),
  by = .(reporter_iso, reporter_desc, proxy)
][order(proxy, -export_value_usd_real_2022)]
exporter_rank_total[, export_rank_total := seq_len(.N), by = proxy]

# Rank exporter countries in the latest available year for each proxy.
latest_year_by_proxy <- indicator_long[
  indicator == "export_producer_signal",
  .(latest_year = max(year, na.rm = TRUE)),
  by = proxy
]
exporter_rank_latest <- merge(
  indicator_long[indicator == "export_producer_signal"],
  latest_year_by_proxy,
  by = "proxy"
)[year == latest_year, .(
  reporter_iso,
  reporter_desc,
  proxy,
  latest_year,
  export_value_usd = value_usd,
  export_value_usd_real_2022 = value_usd_real_2022
)][order(proxy, -export_value_usd_real_2022)]
exporter_rank_latest[, export_rank_latest := seq_len(.N), by = proxy]

# Rank potential trade hubs by the re-export share of imports.
hub_rank <- value_wide[!is.na(re_export_share_of_imports), .(
  reporter_iso,
  reporter_desc,
  year,
  proxy,
  import_value_usd,
  re_export_value_usd,
  net_import_value_usd,
  re_export_share_of_imports,
  trade_hub_flag
)][order(year, proxy, -re_export_share_of_imports)]

# Read literature-based producer-country template for validation.
producer_lit <- fread(producer_lit_file)
if (!all(c("reporter_iso", "producer_country_name", "product_scope", "source_short", "source_url", "notes") %in% names(producer_lit))) {
  stop("Producer literature file has invalid columns: ", producer_lit_file)
}
producer_lit[, `:=`(
  reporter_iso = as.character(reporter_iso),
  producer_country_name = as.character(producer_country_name),
  product_scope = as.character(product_scope),
  source_short = as.character(source_short),
  source_url = as.character(source_url),
  notes = as.character(notes)
)]

# Compare broad-proxy export ranks with countries identified in the literature.
producer_validation <- merge(
  exporter_rank_total[proxy == "broad"],
  producer_lit,
  by = "reporter_iso",
  all.x = TRUE
)
producer_validation[, literature_producer_flag := !is.na(source_short) & nzchar(source_short)]
setorder(producer_validation, export_rank_total)

# Write stable outputs for flow checks, sensitivity indicators and producer validation.
fwrite(value_wide, file.path(out_dir, "comtrade_hs2404_flow_values_wide.csv"))
saveRDS(value_wide, file.path(out_dir, "comtrade_hs2404_flow_values_wide.rds"))
fwrite(indicator_long, file.path(out_dir, "comtrade_hs2404_flow_sensitivity_long.csv"))
saveRDS(indicator_long, file.path(out_dir, "comtrade_hs2404_flow_sensitivity_long.rds"))
fwrite(exporter_rank_total, file.path(out_dir, "comtrade_hs2404_exporter_rank_total.csv"))
fwrite(exporter_rank_latest, file.path(out_dir, "comtrade_hs2404_exporter_rank_latest.csv"))
fwrite(hub_rank, file.path(out_dir, "comtrade_hs2404_re_export_hub_rank.csv"))
fwrite(producer_validation, file.path(out_dir, "comtrade_hs2404_producer_literature_validation.csv"))
fwrite(production, file.path(out_dir, "comtrade_hs2404_production_input_normalized.csv"))

# Also write period-tagged snapshots for reproducibility.
fwrite(value_wide, file.path(out_dir, sprintf("comtrade_hs2404_flow_values_wide_%s.csv", period_tag)))
saveRDS(value_wide, file.path(out_dir, sprintf("comtrade_hs2404_flow_values_wide_%s.rds", period_tag)))
fwrite(indicator_long, file.path(out_dir, sprintf("comtrade_hs2404_flow_sensitivity_long_%s.csv", period_tag)))
saveRDS(indicator_long, file.path(out_dir, sprintf("comtrade_hs2404_flow_sensitivity_long_%s.rds", period_tag)))
fwrite(exporter_rank_total, file.path(out_dir, sprintf("comtrade_hs2404_exporter_rank_total_%s.csv", period_tag)))
fwrite(exporter_rank_latest, file.path(out_dir, sprintf("comtrade_hs2404_exporter_rank_latest_%s.csv", period_tag)))
fwrite(hub_rank, file.path(out_dir, sprintf("comtrade_hs2404_re_export_hub_rank_%s.csv", period_tag)))
fwrite(producer_validation, file.path(out_dir, sprintf("comtrade_hs2404_producer_literature_validation_%s.csv", period_tag)))
fwrite(production, file.path(out_dir, sprintf("comtrade_hs2404_production_input_normalized_%s.csv", period_tag)))

# Print a compact run summary.
cat("Input dynamics rows:", nrow(dynamics), "\n")
cat("Flow wide rows:", nrow(value_wide), "\n")
cat("Sensitivity indicator rows:", nrow(indicator_long), "\n")
cat("Exporter rank rows:", nrow(exporter_rank_total), "\n")
cat("Producer literature rows:", nrow(producer_lit), "\n")
cat("Production rows:", nrow(production), "\n")
cat("Output:", file.path(out_dir, "comtrade_hs2404_flow_sensitivity_long.csv"), "\n")
