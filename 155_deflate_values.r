# ------------------------------------------------------------------------------
# USD inflation adjustment
# ------------------------------------------------------------------------------

library(data.table)

if (!requireNamespace("jsonlite", quietly = TRUE)) {
  stop("Package 'jsonlite' is required. Install it with install.packages('jsonlite').")
}

in_file <- file.path("data", "derived", "comtrade_hs2404_proxies_long.rds")
raw_dir <- file.path("data", "raw", "deflators")
out_dir <- file.path("data", "derived")
dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# Use the nominal proxy output from step 150 as the deflation input.
if (!file.exists(in_file)) {
  stop("Run 150-proxies_v.r first. Missing: ", in_file)
}

# Configure the USD CPI deflator; defaults keep values in 2022 USD.
base_year <- as.integer(Sys.getenv("USD_DEFLATOR_BASE_YEAR", "2022"))
cpi_series <- Sys.getenv("USD_CPI_SERIES", "CPIAUCSL")
cpi_url <- sprintf("https://fred.stlouisfed.org/graph/fredgraph.csv?id=%s", cpi_series)
cpi_cache_file <- file.path(raw_dir, sprintf("fred_%s.csv", cpi_series))

# Read CPI from cache when available, otherwise download and cache it.
fetch_cpi <- function() {
  if (file.exists(cpi_cache_file)) {
    return(fread(cpi_cache_file))
  }

  cpi <- tryCatch(
    fread(cpi_url),
    error = function(e) e
  )
  if (inherits(cpi, "error")) {
    stop("Could not download CPI data from FRED and no cache exists: ", cpi$message)
  }

  fwrite(cpi, cpi_cache_file)
  cpi
}

proxies <- readRDS(in_file)
period_tag <- sprintf("%s_%s", min(proxies$year, na.rm = TRUE), max(proxies$year, na.rm = TRUE))

# Convert monthly CPI into annual averages aligned with Comtrade annual data.
cpi_monthly <- fetch_cpi()
setnames(cpi_monthly, old = names(cpi_monthly), new = c("date", "cpi"), skip_absent = TRUE)
cpi_monthly[, date := as.IDate(date)]
cpi_monthly[, cpi := as.numeric(cpi)]
cpi_monthly <- cpi_monthly[!is.na(date) & !is.na(cpi)]
cpi_monthly[, year := as.integer(format(date, "%Y"))]

cpi_annual <- cpi_monthly[, .(
  usd_cpi = mean(cpi, na.rm = TRUE),
  usd_cpi_months = .N,
  usd_cpi_first_month = min(date),
  usd_cpi_last_month = max(date)
), by = year][order(year)]

# Build the deflator relative to the selected base year.
base_cpi <- cpi_annual[year == base_year, usd_cpi]
if (!length(base_cpi) || is.na(base_cpi) || base_cpi <= 0) {
  stop("Missing or invalid CPI base year: ", base_year)
}

cpi_annual[, `:=`(
  usd_cpi_base_year = base_year,
  usd_cpi_base = base_cpi,
  usd_cpi_deflator_to_base = usd_cpi / base_cpi
)]
cpi_annual[, usd_cpi_adjustment_status := fifelse(
  usd_cpi_months == 12,
  "annual_average_complete",
  "annual_average_partial"
)]

# Attach deflators and stop if any proxy year has no CPI coverage.
proxies <- merge(proxies, cpi_annual, by = "year", all.x = TRUE)
if (proxies[is.na(usd_cpi_deflator_to_base), .N] > 0) {
  missing_years <- proxies[is.na(usd_cpi_deflator_to_base), sort(unique(year))]
  stop("Missing CPI deflator for years: ", paste(missing_years, collapse = ", "))
}

# Preserve nominal USD and add real USD values in the base-year price level.
proxies[, `:=`(
  value_usd_nominal = value_usd,
  value_usd_real_2022 = value_usd / usd_cpi_deflator_to_base,
  value_usd_real_base_year = base_year,
  value_usd_real_method = sprintf("US CPI %s annual average, base %s=1", cpi_series, base_year)
)]

# Put deflated value fields next to the original nominal values.
setcolorder(proxies, c(
  "reporter_code", "reporter_iso", "reporter_desc", "year", "flow_code",
  "flow_desc", "proxy", "proxy_codes", "value_usd", "value_usd_nominal",
  "value_usd_real_2022", "value_usd_real_base_year", "value_usd_real_method",
  "usd_cpi", "usd_cpi_base", "usd_cpi_deflator_to_base",
  "usd_cpi_adjustment_status",
  setdiff(names(proxies), c(
    "reporter_code", "reporter_iso", "reporter_desc", "year", "flow_code",
    "flow_desc", "proxy", "proxy_codes", "value_usd", "value_usd_nominal",
    "value_usd_real_2022", "value_usd_real_base_year", "value_usd_real_method",
    "usd_cpi", "usd_cpi_base", "usd_cpi_deflator_to_base",
    "usd_cpi_adjustment_status"
  ))
))
setorder(proxies, year, reporter_code, flow_code, proxy)

# Write stable and period-tagged outputs, plus the CPI lookup table.
out_csv <- file.path(out_dir, "comtrade_hs2404_proxies_long_deflated.csv")
out_rds <- file.path(out_dir, "comtrade_hs2404_proxies_long_deflated.rds")
fwrite(proxies, out_csv)
saveRDS(proxies, out_rds)
fwrite(proxies, file.path(out_dir, sprintf("comtrade_hs2404_proxies_long_deflated_%s.csv", period_tag)))
saveRDS(proxies, file.path(out_dir, sprintf("comtrade_hs2404_proxies_long_deflated_%s.rds", period_tag)))
fwrite(cpi_annual, file.path(out_dir, "usd_cpi_deflator_annual.csv"))
fwrite(cpi_annual, file.path(out_dir, sprintf("usd_cpi_deflator_annual_%s.csv", period_tag)))

# Print a compact run summary.
cat("Input proxy rows:", nrow(readRDS(in_file)), "\n")
cat("Deflated proxy rows:", nrow(proxies), "\n")
cat("Base year:", base_year, "\n")
cat("CPI source:", cpi_url, "\n")
cat("Output:", out_csv, "\n")
