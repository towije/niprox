# ------------------------------------------------------------------------------
# Cleaning and anomaly flags
# ------------------------------------------------------------------------------

library(data.table)

in_file <- file.path("data", "derived", "comtrade_hs2404_raw_table.rds")
out_dir <- file.path("data", "derived")

# Check that the raw country-year-flow-code table exists before cleaning.
if (!file.exists(in_file)) {
  stop("Run 130-raw_table.r first. Missing: ", in_file)
}

dt <- readRDS(in_file)
period_tag <- sprintf("%s_%s", min(dt$year, na.rm = TRUE), max(dt$year, na.rm = TRUE))

# Validate the columns required for anomaly detection and unit-value checks.
required_cols <- c(
  "reporter_code", "reporter_iso", "reporter_desc", "year", "flow_code",
  "cmd_code", "primary_value_usd", "qty", "qty_unit_abbr", "alt_qty",
  "alt_qty_unit_abbr", "net_weight_kg", "unit_value_qty",
  "unit_value_alt_qty", "unit_value_net_weight"
)
missing_cols <- setdiff(required_cols, names(dt))
if (length(missing_cols)) {
  stop("Missing required columns in input: ", paste(missing_cols, collapse = ", "))
}

clean <- copy(dt)

# Mark rows where any available physical quantity is positive.
clean[, has_positive_quantity := (
  (!is.na(qty) & qty > 0) |
    (!is.na(alt_qty) & alt_qty > 0) |
    (!is.na(net_weight_kg) & net_weight_kg > 0)
)]

# Flag value/quantity inconsistencies that can directly distort value proxies.
clean[, `:=`(
  flag_missing_value = is.na(primary_value_usd),
  flag_negative_value = !is.na(primary_value_usd) & primary_value_usd < 0,
  flag_zero_value_positive_qty = !is.na(primary_value_usd) & primary_value_usd == 0 & has_positive_quantity,
  flag_missing_or_zero_qty_positive_value = !is.na(primary_value_usd) & primary_value_usd > 0 &
    (is.na(qty) | qty <= 0) & (is.na(alt_qty) | alt_qty <= 0) & (is.na(net_weight_kg) | net_weight_kg <= 0),
  flag_qty_unit_na = is.na(qty_unit_abbr) | qty_unit_abbr == "N/A",
  flag_alt_qty_unit_na = is.na(alt_qty_unit_abbr) | alt_qty_unit_abbr == "N/A"
)]

# Identify the dominant reported quantity units within each reporter-flow-code series.
clean[, qty_unit_main := {
  unit_counts <- .N
  unit <- qty_unit_abbr[which.max(tabulate(match(qty_unit_abbr, unique(qty_unit_abbr))))]
  if (unit_counts == 0L) NA_character_ else unit
}, by = .(reporter_code, flow_code, cmd_code)]
clean[, alt_qty_unit_main := {
  unit_counts <- .N
  unit <- alt_qty_unit_abbr[which.max(tabulate(match(alt_qty_unit_abbr, unique(alt_qty_unit_abbr))))]
  if (unit_counts == 0L) NA_character_ else unit
}, by = .(reporter_code, flow_code, cmd_code)]

# Flag reporter-flow-code series where reported units change over time.
clean[, `:=`(
  flag_qty_unit_change = uniqueN(qty_unit_abbr, na.rm = TRUE) > 1,
  flag_alt_qty_unit_change = uniqueN(alt_qty_unit_abbr, na.rm = TRUE) > 1
), by = .(reporter_code, flow_code, cmd_code)]

# Select the most reliable available unit-value basis, preferring net weight.
clean[, uv_basis := fifelse(
  !is.na(unit_value_net_weight), "net_weight_kg",
  fifelse(!is.na(unit_value_qty), "qty", fifelse(!is.na(unit_value_alt_qty), "alt_qty", NA_character_))
)]
clean[, unit_value_selected := fifelse(
  uv_basis == "net_weight_kg", unit_value_net_weight,
  fifelse(uv_basis == "qty", unit_value_qty, unit_value_alt_qty)
)]

# Compare each unit value with reporter-level medians and global tails.
clean[, uv_reporter_median := median(unit_value_selected, na.rm = TRUE), by = .(reporter_code, flow_code, cmd_code)]
clean[is.nan(uv_reporter_median), uv_reporter_median := NA_real_]
clean[, uv_ratio_to_reporter_median := unit_value_selected / uv_reporter_median]

clean[, `:=`(
  uv_global_p01 = quantile(unit_value_selected, 0.01, na.rm = TRUE, type = 7),
  uv_global_p99 = quantile(unit_value_selected, 0.99, na.rm = TRUE, type = 7)
), by = .(flow_code, cmd_code)]
clean[is.nan(uv_global_p01), uv_global_p01 := NA_real_]
clean[is.nan(uv_global_p99), uv_global_p99 := NA_real_]

setorder(clean, reporter_code, flow_code, cmd_code, year)
# Measure year-on-year jumps in selected unit values.
clean[, uv_yoy_log_change := log(unit_value_selected) - shift(log(unit_value_selected)),
  by = .(reporter_code, flow_code, cmd_code)
]

# Convert unit-value diagnostics into row-level warning flags.
clean[, `:=`(
  flag_unit_value_missing = is.na(unit_value_selected) & !flag_missing_value & !flag_zero_value_positive_qty,
  flag_unit_value_global_outlier = !is.na(unit_value_selected) &
    !is.na(uv_global_p01) & !is.na(uv_global_p99) &
    (unit_value_selected < uv_global_p01 | unit_value_selected > uv_global_p99),
  flag_unit_value_reporter_jump = !is.na(uv_ratio_to_reporter_median) &
    (uv_ratio_to_reporter_median >= 10 | uv_ratio_to_reporter_median <= 0.1),
  flag_unit_value_yoy_jump = !is.na(uv_yoy_log_change) & abs(uv_yoy_log_change) > log(10)
)]

# Count all anomaly flags and split them into critical exclusions and warnings.
flag_cols <- grep("^flag_", names(clean), value = TRUE)
clean[, anomaly_n := rowSums(.SD, na.rm = TRUE), .SDcols = flag_cols]
clean[, anomaly_any := anomaly_n > 0]

critical_flag_cols <- c(
  "flag_missing_value",
  "flag_negative_value",
  "flag_zero_value_positive_qty"
)
warning_flag_cols <- setdiff(flag_cols, critical_flag_cols)

clean[, critical_anomaly_n := rowSums(.SD, na.rm = TRUE), .SDcols = critical_flag_cols]
clean[, warning_anomaly_n := rowSums(.SD, na.rm = TRUE), .SDcols = warning_flag_cols]
clean[, `:=`(
  critical_anomaly_any = critical_anomaly_n > 0,
  warning_anomaly_any = warning_anomaly_n > 0
)]

# Keep rows with usable trade values for proxy construction.
clean_for_proxy <- clean[critical_anomaly_any == FALSE]

# Summarise anomaly flags for quick QA and reporting.
flag_summary <- rbindlist(lapply(flag_cols, function(flag_col) {
  clean[get(flag_col) == TRUE, .(
    flag = flag_col,
    n_rows = .N,
    n_reporters = uniqueN(reporter_code),
    value_usd = sum(primary_value_usd, na.rm = TRUE)
  )]
}), fill = TRUE)
if (!nrow(flag_summary)) {
  flag_summary <- data.table(flag = flag_cols, n_rows = 0L, n_reporters = 0L, value_usd = 0)
} else {
  flag_summary <- rbind(
    flag_summary,
    data.table(
      flag = setdiff(flag_cols, flag_summary$flag),
      n_rows = 0L,
      n_reporters = 0L,
      value_usd = 0
    ),
    fill = TRUE
  )
}
setorder(flag_summary, -n_rows, flag)

# Summarise anomaly volume by year and flow.
by_year_flow <- clean[, .(
  n_rows = .N,
  n_anomaly_rows = sum(anomaly_any),
  n_critical_anomaly_rows = sum(critical_anomaly_any),
  n_warning_anomaly_rows = sum(warning_anomaly_any),
  n_clean_rows = sum(!anomaly_any),
  n_clean_for_proxy_rows = sum(!critical_anomaly_any),
  value_usd = sum(primary_value_usd, na.rm = TRUE),
  anomaly_value_usd = sum(fifelse(anomaly_any, primary_value_usd, 0), na.rm = TRUE),
  critical_anomaly_value_usd = sum(fifelse(critical_anomaly_any, primary_value_usd, 0), na.rm = TRUE)
), by = .(year, flow_code)][order(year, flow_code)]

flagged_csv <- file.path(out_dir, "comtrade_hs2404_flagged.csv")
flagged_rds <- file.path(out_dir, "comtrade_hs2404_flagged.rds")
clean_csv <- file.path(out_dir, "comtrade_hs2404_clean_for_proxy.csv")
clean_rds <- file.path(out_dir, "comtrade_hs2404_clean_for_proxy.rds")
flag_summary_csv <- file.path(out_dir, "comtrade_hs2404_anomaly_flag_summary.csv")
by_year_flow_csv <- file.path(out_dir, "comtrade_hs2404_anomaly_summary_by_year_flow.csv")

# Write stable output names used by downstream scripts.
fwrite(clean, flagged_csv)
saveRDS(clean, flagged_rds)
fwrite(clean_for_proxy, clean_csv)
saveRDS(clean_for_proxy, clean_rds)
fwrite(flag_summary, flag_summary_csv)
fwrite(by_year_flow, by_year_flow_csv)

# Also write period-tagged snapshots for reproducibility.
fwrite(clean, file.path(out_dir, sprintf("comtrade_hs2404_flagged_%s.csv", period_tag)))
saveRDS(clean, file.path(out_dir, sprintf("comtrade_hs2404_flagged_%s.rds", period_tag)))
fwrite(clean_for_proxy, file.path(out_dir, sprintf("comtrade_hs2404_clean_for_proxy_%s.csv", period_tag)))
saveRDS(clean_for_proxy, file.path(out_dir, sprintf("comtrade_hs2404_clean_for_proxy_%s.rds", period_tag)))
fwrite(flag_summary, file.path(out_dir, sprintf("comtrade_hs2404_anomaly_flag_summary_%s.csv", period_tag)))
fwrite(by_year_flow, file.path(out_dir, sprintf("comtrade_hs2404_anomaly_summary_by_year_flow_%s.csv", period_tag)))

# Print a compact run summary.
cat("Input rows:", nrow(dt), "\n")
cat("Flagged rows:", nrow(clean), "\n")
cat("Rows with any anomaly:", clean[anomaly_any == TRUE, .N], "\n")
cat("Rows with critical anomaly:", clean[critical_anomaly_any == TRUE, .N], "\n")
cat("Clean rows for value proxy:", nrow(clean_for_proxy), "\n")
cat("Output:", flagged_csv, "\n")
