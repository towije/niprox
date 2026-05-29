# ------------------------------------------------------------------------------
# Proxies coverage
# ------------------------------------------------------------------------------

library(data.table)

in_file <- file.path("data", "derived", "comtrade_hs2404_clean_for_proxy.rds")
out_dir <- file.path("data", "derived")

# Use the cleaned table where rows with critical value anomalies were removed.
if (!file.exists(in_file)) {
  stop("Run 140-cleanig.r first. Missing: ", in_file)
}

dt <- readRDS(in_file)
period_tag <- sprintf("%s_%s", min(dt$year, na.rm = TRUE), max(dt$year, na.rm = TRUE))

# Validate the fields needed to aggregate HS codes into proxy definitions.
required_cols <- c(
  "reporter_code", "reporter_iso", "reporter_desc", "year", "flow_code",
  "flow_desc", "cmd_code", "primary_value_usd", "qty", "alt_qty",
  "net_weight_kg", "warning_anomaly_any", "anomaly_any"
)
missing_cols <- setdiff(required_cols, names(dt))
if (length(missing_cols)) {
  stop("Missing required columns in input: ", paste(missing_cols, collapse = ", "))
}

# Define single-code proxies and broader product baskets.
proxy_specs <- list(
  `240411` = c("240411"),
  `240412` = c("240412"),
  `240419` = c("240419"),
  `240491` = c("240491"),
  `240492` = c("240492"),
  `240499` = c("240499"),
  core = c("240411", "240412", "240419"),
  broad = c("240411", "240412", "240419", "240491", "240492", "240499")
)

# Aggregate values and diagnostics for one proxy definition.
build_proxy <- function(proxy_name, codes) {
  dt[
    cmd_code %in% codes,
    .(
      proxy = proxy_name,
      proxy_codes = paste(codes, collapse = ","),
      n_codes_expected = length(codes),
      n_codes_present = uniqueN(cmd_code),
      codes_present = paste(sort(unique(cmd_code)), collapse = ","),
      value_usd = sum(primary_value_usd, na.rm = TRUE),
      qty = sum(qty, na.rm = TRUE),
      alt_qty = sum(alt_qty, na.rm = TRUE),
      net_weight_kg = sum(net_weight_kg, na.rm = TRUE),
      n_rows = .N,
      n_warning_rows = sum(warning_anomaly_any, na.rm = TRUE),
      n_any_anomaly_rows = sum(anomaly_any, na.rm = TRUE),
      n_unit_value_outlier_rows = sum(flag_unit_value_global_outlier | flag_unit_value_reporter_jump | flag_unit_value_yoy_jump, na.rm = TRUE),
      n_unit_change_rows = sum(flag_qty_unit_change | flag_alt_qty_unit_change, na.rm = TRUE)
    ),
    by = .(reporter_code, reporter_iso, reporter_desc, year, flow_code, flow_desc)
  ]
}

# Build all proxy versions in long form.
proxies <- rbindlist(
  Map(build_proxy, names(proxy_specs), proxy_specs),
  fill = TRUE
)

# Add coverage, log value and aggregate unit-value diagnostics.
proxies[, `:=`(
  code_coverage = n_codes_present / n_codes_expected,
  value_usd_log1p = log1p(value_usd),
  qty = fifelse(qty == 0, NA_real_, qty),
  alt_qty = fifelse(alt_qty == 0, NA_real_, alt_qty),
  net_weight_kg = fifelse(net_weight_kg == 0, NA_real_, net_weight_kg)
)]
proxies[, `:=`(
  unit_value_qty = fifelse(!is.na(qty) & qty > 0, value_usd / qty, NA_real_),
  unit_value_alt_qty = fifelse(!is.na(alt_qty) & alt_qty > 0, value_usd / alt_qty, NA_real_),
  unit_value_net_weight = fifelse(!is.na(net_weight_kg) & net_weight_kg > 0, value_usd / net_weight_kg, NA_real_)
)]

# Compute nominal lag, growth and a preliminary 2022 index.
setorder(proxies, reporter_code, flow_code, proxy, year)
proxies[, value_usd_lag := shift(value_usd), by = .(reporter_code, flow_code, proxy)]
proxies[, value_usd_yoy_log_growth := log1p(value_usd) - log1p(value_usd_lag), by = .(reporter_code, flow_code, proxy)]
proxies[, value_usd_yoy_pct_growth := fifelse(!is.na(value_usd_lag) & value_usd_lag > 0, value_usd / value_usd_lag - 1, NA_real_)]

base_2022 <- proxies[year == 2022, .(
  reporter_code,
  flow_code,
  proxy,
  value_usd_2022 = value_usd
)]
proxies <- merge(proxies, base_2022, by = c("reporter_code", "flow_code", "proxy"), all.x = TRUE)
proxies[, value_index_2022_100 := fifelse(!is.na(value_usd_2022) & value_usd_2022 > 0, 100 * value_usd / value_usd_2022, NA_real_)]

# Put core identifiers and value fields first for easier inspection.
setcolorder(proxies, c(
  "reporter_code", "reporter_iso", "reporter_desc", "year", "flow_code",
  "flow_desc", "proxy", "proxy_codes", "value_usd", "value_usd_lag",
  "value_usd_yoy_log_growth", "value_usd_yoy_pct_growth", "value_index_2022_100",
  "value_usd_2022", "value_usd_log1p", "n_codes_expected",
  "n_codes_present", "code_coverage", "codes_present",
  setdiff(names(proxies), c(
    "reporter_code", "reporter_iso", "reporter_desc", "year", "flow_code",
    "flow_desc", "proxy", "proxy_codes", "value_usd", "value_usd_lag",
    "value_usd_yoy_log_growth", "value_usd_yoy_pct_growth", "value_index_2022_100",
    "value_usd_2022", "value_usd_log1p", "n_codes_expected",
    "n_codes_present", "code_coverage", "codes_present"
  ))
))
setorder(proxies, year, reporter_code, flow_code, proxy)

# Create a wide convenience table with one column per proxy.
proxies_wide <- dcast(
  proxies,
  reporter_code + reporter_iso + reporter_desc + year + flow_code + flow_desc ~ proxy,
  value.var = c("value_usd", "value_usd_yoy_log_growth", "value_usd_yoy_pct_growth", "value_index_2022_100")
)

# Summarise country coverage and warning counts by year, flow and proxy.
summary_by_year_flow_proxy <- proxies[, .(
  n_reporters = uniqueN(reporter_code),
  n_reporters_full_code_coverage = uniqueN(reporter_code[code_coverage == 1]),
  value_usd = sum(value_usd, na.rm = TRUE),
  n_warning_rows = sum(n_warning_rows, na.rm = TRUE),
  n_unit_value_outlier_rows = sum(n_unit_value_outlier_rows, na.rm = TRUE)
), by = .(year, flow_code, proxy)][order(year, flow_code, proxy)]

proxies_long_csv <- file.path(out_dir, "comtrade_hs2404_proxies_long.csv")
proxies_long_rds <- file.path(out_dir, "comtrade_hs2404_proxies_long.rds")
proxies_wide_csv <- file.path(out_dir, "comtrade_hs2404_proxies_wide.csv")
proxies_wide_rds <- file.path(out_dir, "comtrade_hs2404_proxies_wide.rds")
summary_csv <- file.path(out_dir, "comtrade_hs2404_proxies_summary.csv")

# Write stable output names used by deflation and dynamics scripts.
fwrite(proxies, proxies_long_csv)
saveRDS(proxies, proxies_long_rds)
fwrite(proxies_wide, proxies_wide_csv)
saveRDS(proxies_wide, proxies_wide_rds)
fwrite(summary_by_year_flow_proxy, summary_csv)

# Also write period-tagged snapshots for reproducibility.
fwrite(proxies, file.path(out_dir, sprintf("comtrade_hs2404_proxies_long_%s.csv", period_tag)))
saveRDS(proxies, file.path(out_dir, sprintf("comtrade_hs2404_proxies_long_%s.rds", period_tag)))
fwrite(proxies_wide, file.path(out_dir, sprintf("comtrade_hs2404_proxies_wide_%s.csv", period_tag)))
saveRDS(proxies_wide, file.path(out_dir, sprintf("comtrade_hs2404_proxies_wide_%s.rds", period_tag)))
fwrite(summary_by_year_flow_proxy, file.path(out_dir, sprintf("comtrade_hs2404_proxies_summary_%s.csv", period_tag)))

# Print a compact run summary.
cat("Input rows:", nrow(dt), "\n")
cat("Proxy rows:", nrow(proxies), "\n")
cat("Output:", proxies_long_csv, "\n")
