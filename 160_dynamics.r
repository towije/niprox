# ------------------------------------------------------------------------------
#  Dynamics
# ------------------------------------------------------------------------------

library(data.table)

in_file <- file.path("data", "derived", "comtrade_hs2404_proxies_long_deflated.rds")
out_dir <- file.path("data", "derived")

# Use deflated proxies so nominal and real dynamics are produced together.
if (!file.exists(in_file)) {
  stop("Run 155_deflate_values.r first. Missing: ", in_file)
}

proxies <- readRDS(in_file)
period_tag <- sprintf("%s_%s", min(proxies$year, na.rm = TRUE), max(proxies$year, na.rm = TRUE))

# Validate the nominal, real and QA fields needed for dynamics.
required_cols <- c(
  "reporter_code", "reporter_iso", "reporter_desc", "year", "flow_code",
  "flow_desc", "proxy", "proxy_codes", "value_usd", "code_coverage",
  "n_warning_rows", "n_unit_value_outlier_rows", "value_usd_real_2022",
  "usd_cpi_deflator_to_base"
)
missing_cols <- setdiff(required_cols, names(proxies))
if (length(missing_cols)) {
  stop("Missing required columns in input: ", paste(missing_cols, collapse = ", "))
}

dynamics <- copy(proxies)

# Remove older dynamic columns so the script can be rerun safely.
old_dynamic_cols <- intersect(
  names(dynamics),
  c(
    "value_usd_lag", "value_usd_yoy_log_growth", "value_usd_yoy_pct_growth",
    "value_index_2022_100", "value_usd_2022", "value_usd_log1p",
    "value_usd_real_2022_log1p", "value_usd_real_2022_lag",
    "real_yoy_log1p_change", "real_yoy_pct_change",
    "value_usd_real_2022_base", "real_index_2022_100",
    "real_log1p_change_from_2022"
  )
)
if (length(old_dynamic_cols)) {
  dynamics[, (old_dynamic_cols) := NULL]
}
setorder(dynamics, reporter_code, flow_code, proxy, year)

# Compute log(1+x) values and lagged nominal/real values by series.
dynamics[, `:=`(
  value_usd_log1p = log1p(value_usd),
  value_usd_lag = shift(value_usd),
  value_usd_log1p_lag = shift(log1p(value_usd)),
  value_usd_real_2022_log1p = log1p(value_usd_real_2022),
  value_usd_real_2022_lag = shift(value_usd_real_2022),
  value_usd_real_2022_log1p_lag = shift(log1p(value_usd_real_2022))
), by = .(reporter_code, flow_code, proxy)]

# Compute year-on-year dynamics in log-point and percent terms.
dynamics[, `:=`(
  yoy_log1p_change = value_usd_log1p - value_usd_log1p_lag,
  yoy_pct_change = fifelse(!is.na(value_usd_lag) & value_usd_lag > 0, value_usd / value_usd_lag - 1, NA_real_),
  real_yoy_log1p_change = value_usd_real_2022_log1p - value_usd_real_2022_log1p_lag,
  real_yoy_pct_change = fifelse(
    !is.na(value_usd_real_2022_lag) & value_usd_real_2022_lag > 0,
    value_usd_real_2022 / value_usd_real_2022_lag - 1,
    NA_real_
  )
)]

# Attach 2022 bases and calculate nominal and real indices.
base_2022 <- dynamics[year == 2022, .(
  reporter_code,
  flow_code,
  proxy,
  value_usd_2022 = value_usd,
  value_usd_log1p_2022 = value_usd_log1p,
  value_usd_real_2022_base = value_usd_real_2022,
  value_usd_real_2022_log1p_base = value_usd_real_2022_log1p
)]
dynamics <- merge(dynamics, base_2022, by = c("reporter_code", "flow_code", "proxy"), all.x = TRUE)
dynamics[, `:=`(
  index_2022_100 = fifelse(!is.na(value_usd_2022) & value_usd_2022 > 0, 100 * value_usd / value_usd_2022, NA_real_),
  log1p_change_from_2022 = value_usd_log1p - value_usd_log1p_2022,
  real_index_2022_100 = fifelse(
    !is.na(value_usd_real_2022_base) & value_usd_real_2022_base > 0,
    100 * value_usd_real_2022 / value_usd_real_2022_base,
    NA_real_
  ),
  real_log1p_change_from_2022 = value_usd_real_2022_log1p - value_usd_real_2022_log1p_base,
  has_2022_base = !is.na(value_usd_2022) & value_usd_2022 > 0
)]

# Label rows depending on whether a valid 2022 base exists.
dynamics[, `:=`(
  dynamics_status = fifelse(
    year == 2022 & has_2022_base, "base_2022",
    fifelse(has_2022_base, "indexed_to_2022", "no_2022_base")
  )
)]

# Put the main dynamics fields first in the output table.
setcolorder(dynamics, c(
  "reporter_code", "reporter_iso", "reporter_desc", "year", "flow_code",
  "flow_desc", "proxy", "proxy_codes", "value_usd", "value_usd_real_2022",
  "usd_cpi_deflator_to_base", "value_usd_log1p", "value_usd_real_2022_log1p",
  "value_usd_lag", "value_usd_real_2022_lag", "yoy_log1p_change",
  "real_yoy_log1p_change", "yoy_pct_change", "real_yoy_pct_change",
  "value_usd_2022", "value_usd_real_2022_base", "index_2022_100",
  "real_index_2022_100", "log1p_change_from_2022",
  "real_log1p_change_from_2022", "has_2022_base",
  "dynamics_status",
  setdiff(names(dynamics), c(
    "reporter_code", "reporter_iso", "reporter_desc", "year", "flow_code",
    "flow_desc", "proxy", "proxy_codes", "value_usd", "value_usd_real_2022",
    "usd_cpi_deflator_to_base", "value_usd_log1p", "value_usd_real_2022_log1p",
    "value_usd_lag", "value_usd_real_2022_lag", "yoy_log1p_change",
    "real_yoy_log1p_change", "yoy_pct_change", "real_yoy_pct_change",
    "value_usd_2022", "value_usd_real_2022_base", "index_2022_100",
    "real_index_2022_100", "log1p_change_from_2022",
    "real_log1p_change_from_2022", "has_2022_base",
    "dynamics_status"
  ))
))
setorder(dynamics, year, reporter_code, flow_code, proxy)

# Build global aggregate dynamics by summing reporter values first.
aggregate_dynamics <- dynamics[, .(
  value_usd = sum(value_usd, na.rm = TRUE),
  value_usd_real_2022 = sum(value_usd_real_2022, na.rm = TRUE),
  value_usd_log1p = log1p(sum(value_usd, na.rm = TRUE)),
  value_usd_real_2022_log1p = log1p(sum(value_usd_real_2022, na.rm = TRUE)),
  n_reporters = uniqueN(reporter_code),
  n_reporters_with_2022_base = uniqueN(reporter_code[has_2022_base == TRUE]),
  n_reporters_full_code_coverage = uniqueN(reporter_code[code_coverage == 1]),
  n_warning_rows = sum(n_warning_rows, na.rm = TRUE),
  n_unit_value_outlier_rows = sum(n_unit_value_outlier_rows, na.rm = TRUE)
), by = .(year, flow_code, flow_desc, proxy)][order(flow_code, proxy, year)]

# Add lagged aggregate values and year-on-year aggregate growth.
aggregate_dynamics[, `:=`(
  value_usd_lag = shift(value_usd),
  value_usd_log1p_lag = shift(value_usd_log1p),
  value_usd_real_2022_lag = shift(value_usd_real_2022),
  value_usd_real_2022_log1p_lag = shift(value_usd_real_2022_log1p)
), by = .(flow_code, proxy)]
aggregate_dynamics[, `:=`(
  yoy_log1p_change = value_usd_log1p - value_usd_log1p_lag,
  yoy_pct_change = fifelse(!is.na(value_usd_lag) & value_usd_lag > 0, value_usd / value_usd_lag - 1, NA_real_),
  real_yoy_log1p_change = value_usd_real_2022_log1p - value_usd_real_2022_log1p_lag,
  real_yoy_pct_change = fifelse(
    !is.na(value_usd_real_2022_lag) & value_usd_real_2022_lag > 0,
    value_usd_real_2022 / value_usd_real_2022_lag - 1,
    NA_real_
  )
)]

# Attach aggregate 2022 bases and calculate aggregate indices.
aggregate_base_2022 <- aggregate_dynamics[year == 2022, .(
  flow_code,
  proxy,
  aggregate_value_usd_2022 = value_usd,
  aggregate_value_usd_log1p_2022 = value_usd_log1p,
  aggregate_value_usd_real_2022_base = value_usd_real_2022,
  aggregate_value_usd_real_2022_log1p_base = value_usd_real_2022_log1p
)]
aggregate_dynamics <- merge(aggregate_dynamics, aggregate_base_2022, by = c("flow_code", "proxy"), all.x = TRUE)
aggregate_dynamics[, `:=`(
  aggregate_index_2022_100 = fifelse(
    !is.na(aggregate_value_usd_2022) & aggregate_value_usd_2022 > 0,
    100 * value_usd / aggregate_value_usd_2022,
    NA_real_
  ),
  aggregate_log1p_change_from_2022 = value_usd_log1p - aggregate_value_usd_log1p_2022,
  aggregate_real_index_2022_100 = fifelse(
    !is.na(aggregate_value_usd_real_2022_base) & aggregate_value_usd_real_2022_base > 0,
    100 * value_usd_real_2022 / aggregate_value_usd_real_2022_base,
    NA_real_
  ),
  aggregate_real_log1p_change_from_2022 = value_usd_real_2022_log1p - aggregate_value_usd_real_2022_log1p_base
)]
setorder(aggregate_dynamics, year, flow_code, proxy)

# Keep import-specific outputs because imports are the main availability proxy.
import_dynamics <- dynamics[flow_code == "M"]
import_aggregate_dynamics <- aggregate_dynamics[flow_code == "M"]

# Create a wide convenience table with one column group per proxy.
dynamics_wide <- dcast(
  dynamics,
  reporter_code + reporter_iso + reporter_desc + year + flow_code + flow_desc ~ proxy,
  value.var = c(
    "value_usd", "value_usd_real_2022", "value_usd_log1p",
    "value_usd_real_2022_log1p", "yoy_log1p_change",
    "real_yoy_log1p_change", "index_2022_100",
    "real_index_2022_100", "log1p_change_from_2022",
    "real_log1p_change_from_2022"
  )
)

dynamics_long_csv <- file.path(out_dir, "comtrade_hs2404_dynamics_long.csv")
dynamics_long_rds <- file.path(out_dir, "comtrade_hs2404_dynamics_long.rds")
dynamics_wide_csv <- file.path(out_dir, "comtrade_hs2404_dynamics_wide.csv")
dynamics_wide_rds <- file.path(out_dir, "comtrade_hs2404_dynamics_wide.rds")
aggregate_csv <- file.path(out_dir, "comtrade_hs2404_dynamics_aggregate.csv")
aggregate_rds <- file.path(out_dir, "comtrade_hs2404_dynamics_aggregate.rds")
import_long_csv <- file.path(out_dir, "comtrade_hs2404_import_dynamics_long.csv")
import_aggregate_csv <- file.path(out_dir, "comtrade_hs2404_import_dynamics_aggregate.csv")

# Write stable output names used by reporting and sensitivity scripts.
fwrite(dynamics, dynamics_long_csv)
saveRDS(dynamics, dynamics_long_rds)
fwrite(dynamics_wide, dynamics_wide_csv)
saveRDS(dynamics_wide, dynamics_wide_rds)
fwrite(aggregate_dynamics, aggregate_csv)
saveRDS(aggregate_dynamics, aggregate_rds)
fwrite(import_dynamics, import_long_csv)
fwrite(import_aggregate_dynamics, import_aggregate_csv)

# Also write period-tagged snapshots for reproducibility.
fwrite(dynamics, file.path(out_dir, sprintf("comtrade_hs2404_dynamics_long_%s.csv", period_tag)))
saveRDS(dynamics, file.path(out_dir, sprintf("comtrade_hs2404_dynamics_long_%s.rds", period_tag)))
fwrite(dynamics_wide, file.path(out_dir, sprintf("comtrade_hs2404_dynamics_wide_%s.csv", period_tag)))
saveRDS(dynamics_wide, file.path(out_dir, sprintf("comtrade_hs2404_dynamics_wide_%s.rds", period_tag)))
fwrite(aggregate_dynamics, file.path(out_dir, sprintf("comtrade_hs2404_dynamics_aggregate_%s.csv", period_tag)))
saveRDS(aggregate_dynamics, file.path(out_dir, sprintf("comtrade_hs2404_dynamics_aggregate_%s.rds", period_tag)))
fwrite(import_dynamics, file.path(out_dir, sprintf("comtrade_hs2404_import_dynamics_long_%s.csv", period_tag)))
fwrite(import_aggregate_dynamics, file.path(out_dir, sprintf("comtrade_hs2404_import_dynamics_aggregate_%s.csv", period_tag)))

# Print a compact run summary.
cat("Input proxy rows:", nrow(proxies), "\n")
cat("Dynamics rows:", nrow(dynamics), "\n")
cat("Import dynamics rows:", nrow(import_dynamics), "\n")
cat("Output:", dynamics_long_csv, "\n")
