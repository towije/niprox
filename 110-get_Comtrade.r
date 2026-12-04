# ------------------------------------------------------------------------------
# Comtrade Acquisition
# ------------------------------------------------------------------------------

library(data.table)

if (!requireNamespace("jsonlite", quietly = TRUE)) {
  stop("Package 'jsonlite' is required. Install it with install.packages('jsonlite').")
}

# Use the same dynamic year window as the availability script.
start_year <- as.integer(Sys.getenv("COMTRADE_START_YEAR", "2022"))
end_year <- as.integer(Sys.getenv("COMTRADE_END_YEAR", format(Sys.Date(), "%Y")))
if (is.na(start_year) || is.na(end_year) || end_year < start_year) {
  stop("Invalid year range. Check COMTRADE_START_YEAR and COMTRADE_END_YEAR.")
}
years <- seq.int(start_year, end_year)
period_tag <- sprintf("%s_%s", min(years), max(years))
type_code <- "C"
freq_code <- "A"
cl_code <- "HS"
hs2022_code <- "H6"
partner_world <- "0"
cmd_codes <- c("240411", "240412", "240419", "240491", "240492", "240499")
flow_codes <- c("M", "X", "RM", "RX")

# Raw JSON cache is per reporter-year; derived outputs are rebuilt from cache.
raw_dir <- file.path("data", "raw", "comtrade", "hs2404")
out_dir <- file.path("data", "derived")
dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

availability_file <- file.path(out_dir, "comtrade_availability_country_year_flow_hs2022.rds")
if (!file.exists(availability_file)) {
  availability_snapshots <- list.files(
    out_dir,
    pattern = "^comtrade_availability_country_year_flow_hs2022_[0-9]{4}_[0-9]{4}\\.rds$",
    full.names = TRUE
  )
  if (length(availability_snapshots)) {
    availability_file <- availability_snapshots[which.max(file.info(availability_snapshots)$mtime)]
  }
}
if (!file.exists(availability_file)) {
  stop("Run 100-availability_list.r first. Missing: ", availability_file)
}

# Restrict downloads to reporter-years available under HS 2022.
availability <- readRDS(availability_file)
for (field in c("lastReleased", "datasetChecksum")) {
  if (!field %in% names(availability)) availability[, (field) := NA_character_]
  availability[, (field) := as.character(get(field))]
}
reporter_years <- unique(
  availability[
    is_hs2022 == TRUE & year %in% years,
    .(reporter_code, reporter_desc, reporterISO, year, lastReleased, datasetChecksum)
  ]
)
setorder(reporter_years, year, reporter_code)
if (anyDuplicated(reporter_years[, .(reporter_code, year)])) {
  stop("Conflicting availability versions for the same reporter-year.")
}
if (!nrow(reporter_years)) {
  stop("No HS 2022 reporter-years available for requested years: ", paste(range(years), collapse = "-"))
}

comtrade_key <- Sys.getenv("COMTRADE_KEY")
endpoint <- if (nzchar(comtrade_key)) "data/v1/get" else "public/v1/preview"
base_url <- sprintf(
  "https://comtradeapi.un.org/%s/%s/%s/%s",
  endpoint, type_code, freq_code, cl_code
)
request_pause <- as.numeric(Sys.getenv("COMTRADE_REQUEST_PAUSE", if (nzchar(comtrade_key)) "0.1" else "0.35"))

# Fetch JSON only for missing or revised reporter-years.
fetch_json <- function(url, query = list(), tries = 4L, pause = 8) {
  query <- query[!vapply(query, is.null, logical(1))]
  if (length(query)) {
    url <- paste0(
      url,
      "?",
      paste(
        paste0(
          utils::URLencode(names(query), reserved = TRUE),
          "=",
          utils::URLencode(as.character(query), reserved = TRUE)
        ),
        collapse = "&"
      )
    )
  }

  for (i in seq_len(tries)) {
    res <- tryCatch(
      paste(readLines(url, warn = FALSE), collapse = "\n"),
      error = function(e) e
    )

    if (!inherits(res, "error")) {
      json <- jsonlite::fromJSON(res, flatten = TRUE)
      if (!is.null(json$error) && nzchar(as.character(json$error))) {
        stop(sprintf("Comtrade API error: %s", json$error))
      }
      return(json)
    }

    if (i == tries) {
      stop(sprintf("Comtrade request failed after %s tries: %s", tries, res$message))
    }

    Sys.sleep(pause * i)
  }
}

# Deterministic cache filename for the reporter-year request.
cache_name <- function(reporter_code, year) {
  sprintf(
    "comtrade_%s_%s_%s_reporter_%s_year_%s_partner_%s_cmd_%s_flow_%s.json",
    type_code,
    freq_code,
    cl_code,
    reporter_code,
    year,
    partner_world,
    paste(cmd_codes, collapse = "-"),
    paste(flow_codes, collapse = "-")
  )
}

# Audit which reporter-year requests were already cached before this run.
request_plan <- copy(reporter_years)
request_plan[, cache_file := file.path(raw_dir, cache_name(reporter_code, year))]
request_plan[, cached_before_run := file.exists(cache_file)]
request_plan[, action := NA_character_]

version_matches <- function(saved, current) {
  fields <- c("lastReleased", "datasetChecksum")
  # Missing version information cannot establish that the cache is current.
  all(vapply(fields, function(field) {
    a <- saved[[field]]
    b <- current[[field]]
    length(a) == 1L && length(b) == 1L && !is.na(a) && !is.na(b) &&
      nzchar(as.character(a)) && nzchar(as.character(b)) &&
      identical(as.character(a), as.character(b))
  }, logical(1)))
}

write_cache <- function(json, cache_file) {
  tmp <- tempfile(tmpdir = dirname(cache_file))
  on.exit(unlink(tmp), add = TRUE)
  jsonlite::write_json(json, tmp, pretty = TRUE, auto_unbox = TRUE, null = "null")
  if (!file.rename(tmp, cache_file)) stop("Cannot replace cache: ", cache_file)
}

# Existing caches predate version metadata. Use the availability snapshot that
# preceded their download, retained by script 100, when it is available.
legacy_version <- function(reporter, year, cache_file) {
  baseline <- file.path("data", "raw", "comtrade",
                        sprintf("availability_%s_%s_%s_%s.baseline.json",
                                type_code, freq_code, cl_code, year))
  if (!file.exists(baseline) || file.info(baseline)$mtime > file.info(cache_file)$mtime) {
    return(NULL)
  }
  rows <- as.data.table(jsonlite::fromJSON(baseline, flatten = TRUE)$data)
  if (!all(c("reporterCode", "classificationCode", "lastReleased", "datasetChecksum") %in% names(rows))) {
    return(NULL)
  }
  rows <- rows[reporterCode == reporter & classificationCode == hs2022_code]
  if (nrow(rows) != 1L) return(NULL)
  as.list(rows[, .(lastReleased, datasetChecksum)])
}

# Read one reporter-year from cache or download it from Comtrade.
read_trade_reporter_year <- function(reporter_code, year) {
  cache_file <- file.path(raw_dir, cache_name(reporter_code, year))
  idx <- which(request_plan$reporter_code == reporter_code & request_plan$year == year)
  current_version <- as.list(request_plan[idx, .(lastReleased, datasetChecksum)])
  json <- NULL
  saved_version <- NULL

  if (file.exists(cache_file)) {
    json <- jsonlite::fromJSON(cache_file, flatten = TRUE)
    saved_version <- json$niprox_cache_version
    if (is.null(saved_version)) saved_version <- legacy_version(reporter_code, year, cache_file)
  }
  if (!is.null(json) && version_matches(saved_version, current_version)) {
    request_plan[idx, action := "reused"]
    if (is.null(json$niprox_cache_version)) {
      json$niprox_cache_version <- current_version
      write_cache(json, cache_file)
    }
  } else {
    request_plan[idx, action := if (file.exists(cache_file)) "refreshed" else "downloaded"]
    query <- list(
      reporterCode = reporter_code,
      period = year,
      partnerCode = partner_world,
      cmdCode = paste(cmd_codes, collapse = ","),
      flowCode = paste(flow_codes, collapse = ","),
      maxRecords = 500,
      format = "JSON",
      includeDesc = "true"
    )
    if (nzchar(comtrade_key)) query[["subscription-key"]] <- comtrade_key

    json <- fetch_json(base_url, query = query)
    if (!"data" %in% names(json)) stop("Missing data field in Comtrade response.")
    json$niprox_cache_version <- current_version
    write_cache(json, cache_file)
    Sys.sleep(request_pause)
  }

  if (is.null(json$data) || !nrow(as.data.table(json$data))) {
    return(data.table())
  }

  dt <- as.data.table(json$data)
  dt[, `:=`(
    requested_reporter_code = as.integer(reporter_code),
    requested_year = as.integer(year),
    requested_partner_code = as.integer(partner_world),
    requested_cmd_codes = paste(cmd_codes, collapse = ","),
    requested_flow_codes = paste(flow_codes, collapse = ",")
  )]
  dt[]
}

# Combine all reporter-year responses into one raw table.
trade_raw <- rbindlist(
  mapply(
    read_trade_reporter_year,
    reporter_years$reporter_code,
    reporter_years$year,
    SIMPLIFY = FALSE
  ),
  fill = TRUE
)

if (!nrow(trade_raw)) {
  stop("No Comtrade rows returned for HS 2404 basket.")
}

# Harmonize selected Comtrade response fields into local snake_case names.
setnames(
  trade_raw,
  old = intersect(
    names(trade_raw),
    c(
      "refYear", "refMonth", "reporterCode", "reporterISO", "reporterDesc",
      "partnerCode", "partnerISO", "partnerDesc", "cmdCode", "cmdDesc",
      "flowCode", "flowDesc", "primaryValue", "qtyUnitCode", "qtyUnitAbbr",
      "qty", "altQtyUnitCode", "altQtyUnitAbbr", "altQty", "netWgt",
      "grossWgt", "isReported", "isAggregate"
    )
  ),
  new = c(
    refYear = "year",
    refMonth = "month",
    reporterCode = "reporter_code",
    reporterISO = "reporter_iso",
    reporterDesc = "reporter_desc",
    partnerCode = "partner_code",
    partnerISO = "partner_iso",
    partnerDesc = "partner_desc",
    cmdCode = "cmd_code",
    cmdDesc = "cmd_desc",
    flowCode = "flow_code",
    flowDesc = "flow_desc",
    primaryValue = "primary_value_usd",
    qtyUnitCode = "qty_unit_code",
    qtyUnitAbbr = "qty_unit_abbr",
    qty = "qty",
    altQtyUnitCode = "alt_qty_unit_code",
    altQtyUnitAbbr = "alt_qty_unit_abbr",
    altQty = "alt_qty",
    netWgt = "net_weight_kg",
    grossWgt = "gross_weight_kg",
    isReported = "is_reported",
    isAggregate = "is_aggregate"
  )[intersect(
    names(trade_raw),
    c(
      "refYear", "refMonth", "reporterCode", "reporterISO", "reporterDesc",
      "partnerCode", "partnerISO", "partnerDesc", "cmdCode", "cmdDesc",
      "flowCode", "flowDesc", "primaryValue", "qtyUnitCode", "qtyUnitAbbr",
      "qty", "altQtyUnitCode", "altQtyUnitAbbr", "altQty", "netWgt",
      "grossWgt", "isReported", "isAggregate"
    )
  )],
  skip_absent = TRUE
)

trade <- copy(trade_raw)

# Add local flags confirming the returned data match the requested scope.
trade[, `:=`(
  year = as.integer(year),
  reporter_code = as.integer(reporter_code),
  partner_code = as.integer(partner_code),
  cmd_code = as.character(cmd_code),
  flow_code = as.character(flow_code),
  primary_value_usd = as.numeric(primary_value_usd),
  nomenclature = cl_code,
  classification_code = hs2022_code,
  is_world_partner = partner_code == as.integer(partner_world),
  is_target_cmd_code = cmd_code %in% cmd_codes,
  is_target_flow = flow_code %in% flow_codes
)]

preferred_cols <- c(
  "reporter_code", "reporter_iso", "reporter_desc", "year", "flow_code",
  "flow_desc", "partner_code", "partner_iso", "partner_desc", "cmd_code",
  "cmd_desc", "primary_value_usd", "qty", "qty_unit_code", "qty_unit_abbr",
  "alt_qty", "alt_qty_unit_code", "alt_qty_unit_abbr", "net_weight_kg",
  "gross_weight_kg", "nomenclature", "classification_code",
  "is_world_partner", "is_target_cmd_code", "is_target_flow"
)
setcolorder(trade, c(intersect(preferred_cols, names(trade)), setdiff(names(trade), preferred_cols)))
setorder(trade, year, reporter_code, flow_code, cmd_code)

# Write stable outputs and range-stamped snapshots.
raw_csv <- file.path(out_dir, "comtrade_hs2404_raw.csv")
world_csv <- file.path(out_dir, "comtrade_hs2404_world_flows.csv")
world_rds <- file.path(out_dir, "comtrade_hs2404_world_flows.rds")
summary_csv <- file.path(out_dir, "comtrade_hs2404_world_flows_summary.csv")

fwrite(trade_raw, raw_csv)
fwrite(trade, world_csv)
saveRDS(trade, world_rds)

fwrite(trade_raw, file.path(out_dir, sprintf("comtrade_hs2404_raw_%s.csv", period_tag)))
fwrite(trade, file.path(out_dir, sprintf("comtrade_hs2404_world_flows_%s.csv", period_tag)))
saveRDS(trade, file.path(out_dir, sprintf("comtrade_hs2404_world_flows_%s.rds", period_tag)))
fwrite(request_plan, file.path(out_dir, sprintf("comtrade_hs2404_request_cache_status_%s.csv", period_tag)))

summary_by_year_flow <- trade[
  is_world_partner == TRUE & is_target_cmd_code == TRUE & is_target_flow == TRUE,
  .(
    n_rows = .N,
    n_reporters = uniqueN(reporter_code),
    value_usd = sum(primary_value_usd, na.rm = TRUE)
  ),
  by = .(year, flow_code)
][order(year, flow_code)]
fwrite(summary_by_year_flow, summary_csv)
fwrite(summary_by_year_flow, file.path(out_dir, sprintf("comtrade_hs2404_world_flows_summary_%s.csv", period_tag)))

cat("Years:", paste(range(years), collapse = "-"), "\n")
cat("Reporter-years requested:", nrow(reporter_years), "\n")
cat("Reporter-years already cached:", request_plan[cached_before_run == TRUE, .N], "\n")
cat("Reporter-years reused:", request_plan[action == "reused", .N], "\n")
cat("Reporter-years newly downloaded:", request_plan[action == "downloaded", .N], "\n")
cat("Reporter-years refreshed:", request_plan[action == "refreshed", .N], "\n")
cat("Rows returned:", nrow(trade), "\n")
cat("Endpoint:", base_url, "\n")
cat("Output:", world_csv, "\n")
