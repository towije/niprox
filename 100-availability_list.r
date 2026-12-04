# ------------------------------------------------------------------------------
# Availability: country-year-flow-nomenclature dla HS 2022.
# ------------------------------------------------------------------------------

library(data.table)

if (!requireNamespace("jsonlite", quietly = TRUE)) {
  stop("Package 'jsonlite' is required. Install it with install.packages('jsonlite').")
}

# Define a dynamic extraction window. Override with COMTRADE_START_YEAR and
# COMTRADE_END_YEAR when rerunning historical or partial updates.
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
flow_codes <- c("M", "X", "RM", "RX")

# Keep raw API responses separate from normalized derived outputs.
raw_dir <- file.path("data", "raw", "comtrade")
out_dir <- file.path("data", "derived")
dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

comtrade_key <- Sys.getenv("COMTRADE_KEY")
endpoint <- if (nzchar(comtrade_key)) "data" else "public"

# UN Comtrade availability endpoint for annual commodity trade under HS.
base_url <- sprintf(
  "https://comtradeapi.un.org/%s/v1/getDa/%s/%s/%s",
  endpoint, type_code, freq_code, cl_code
)

# Fetch the current availability on every run.
fetch_json <- function(url, query = list(), tries = 4L, pause = 5) {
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
      return(jsonlite::fromJSON(res, flatten = TRUE))
    }

    if (i == tries) {
      stop(sprintf("Comtrade request failed after %s tries: %s", tries, res$message))
    }

    Sys.sleep(pause * i)
  }
}

# Preserve the pre-migration availability for existing trade caches.
# Never replace a valid cache with an API error or a partially written file.
read_availability_year <- function(year) {
  cache_file <- file.path(raw_dir, sprintf("availability_%s_%s_%s_%s.json", type_code, freq_code, cl_code, year))

  baseline_file <- sub("\\.json$", ".baseline.json", cache_file)
  if (file.exists(cache_file) && !file.exists(baseline_file)) {
    if (!file.copy(cache_file, baseline_file, copy.date = TRUE)) {
      stop("Cannot preserve availability baseline: ", baseline_file)
    }
  }
  query <- list(period = year)
  if (nzchar(comtrade_key)) query[["subscription-key"]] <- comtrade_key
  json <- fetch_json(base_url, query = query)
  if ((!is.null(json$error) && any(nzchar(as.character(json$error)))) ||
      !"data" %in% names(json)) stop("Invalid Comtrade availability response for ", year)
  tmp <- tempfile(tmpdir = raw_dir)
  on.exit(unlink(tmp), add = TRUE)
  jsonlite::write_json(json, tmp, pretty = TRUE, auto_unbox = TRUE, null = "null")
  if (!file.rename(tmp, cache_file)) stop("Cannot replace cache: ", cache_file)

  if (is.null(json$data) || !nrow(as.data.table(json$data))) {
    return(data.table())
  }

  dt <- as.data.table(json$data)
  dt[, requested_year := as.integer(year)]
  dt[]
}

# Audit which year-level availability files existed before this run.
cache_status <- data.table(
  year = years,
  cache_file = file.path(raw_dir, sprintf("availability_%s_%s_%s_%s.json", type_code, freq_code, cl_code, years))
)
cache_status[, cached_before_run := file.exists(cache_file)]

availability_raw <- rbindlist(lapply(years, read_availability_year), fill = TRUE)
cache_status[, refreshed_this_run := TRUE]

# Harmonize selected API fields into local snake_case names.
setnames(
  availability_raw,
  old = intersect(
    names(availability_raw),
    c("reportercode", "reporterCode", "reporterDesc", "reporterdesc", "period", "refYear", "classificationCode")
  ),
  new = c(
    reportercode = "reporter_code",
    reporterCode = "reporter_code",
    reporterDesc = "reporter_desc",
    reporterdesc = "reporter_desc",
    period = "period",
    refYear = "ref_year",
    classificationCode = "classification_code"
  )[intersect(
    names(availability_raw),
    c("reportercode", "reporterCode", "reporterDesc", "reporterdesc", "period", "refYear", "classificationCode")
  )],
  skip_absent = TRUE
)

if (!"period" %in% names(availability_raw)) {
  availability_raw[, period := requested_year]
}

if (!"classification_code" %in% names(availability_raw)) {
  availability_raw[, classification_code := NA_character_]
}

flow_candidates <- list(
  M = c("M", "m", "import", "imports", "Import", "Imports", "hasImport", "hasImports"),
  X = c("X", "x", "export", "exports", "Export", "Exports", "hasExport", "hasExports"),
  RX = c("RX", "rx", "reExport", "reExports", "ReExport", "ReExports", "hasReExport", "hasReExports"),
  RM = c("RM", "rm", "reImport", "reImports", "ReImport", "ReImports", "hasReImport", "hasReImports")
)

flow_cols <- unique(unlist(flow_candidates))
flow_cols <- intersect(flow_cols, names(availability_raw))

# The current getDa response is dataset-level. If future responses expose flow
# fields, use them; otherwise expand country-year datasets to target flows.
if ("flowCode" %in% names(availability_raw) || "flowcode" %in% names(availability_raw)) {
  flow_col <- if ("flowCode" %in% names(availability_raw)) "flowCode" else "flowcode"
  availability <- copy(availability_raw)
  setnames(availability, flow_col, "flow_code")
  availability[, has_data := TRUE]
} else if (length(flow_cols)) {
  id_cols <- setdiff(names(availability_raw), flow_cols)
  availability <- melt(
    availability_raw,
    id.vars = id_cols,
    measure.vars = flow_cols,
    variable.name = "flow_source",
    value.name = "availability_flag"
  )
  availability[, flow_code := fifelse(
    flow_source %in% flow_candidates$M, "M",
    fifelse(
      flow_source %in% flow_candidates$X, "X",
      fifelse(
        flow_source %in% flow_candidates$RX, "RX",
        fifelse(flow_source %in% flow_candidates$RM, "RM", NA_character_)
      )
    )
  )]
  availability[, has_data := availability_flag %in% c(TRUE, "TRUE", "true", "T", "t", "1", 1, "I", "E", "R", "M")]
  availability <- availability[!is.na(flow_code) & has_data == TRUE]
} else {
  availability <- copy(availability_raw)
  availability <- availability[, .(flow_code = flow_codes), by = names(availability)]
  availability[, has_data := TRUE]
  availability[, flow_availability_source := "expanded_from_dataset_availability"]
}

availability[, `:=`(
  year = as.integer(substr(as.character(period), 1, 4)),
  type_code = type_code,
  freq_code = freq_code,
  nomenclature = cl_code
)]
availability[, is_hs2022 := classification_code == hs2022_code]
availability[, is_requested_year := year %in% years]

preferred_cols <- c(
  "reporter_code", "reporter_desc", "year", "period", "flow_code",
  "nomenclature", "classification_code", "is_hs2022", "type_code",
  "freq_code", "has_data", "flow_availability_source"
)
setcolorder(availability, c(intersect(preferred_cols, names(availability)), setdiff(names(availability), preferred_cols)))
setorder(availability, year, reporter_code, flow_code)

# Write stable "latest" outputs and range-stamped snapshots.
raw_csv <- file.path(out_dir, "comtrade_availability_raw.csv")
hs_csv <- file.path(out_dir, "comtrade_availability_country_year_flow_hs.csv")
hs_rds <- file.path(out_dir, "comtrade_availability_country_year_flow_hs.rds")
hs2022_csv <- file.path(out_dir, "comtrade_availability_country_year_flow_hs2022.csv")
hs2022_rds <- file.path(out_dir, "comtrade_availability_country_year_flow_hs2022.rds")

fwrite(availability_raw, raw_csv)
fwrite(availability, hs_csv)
saveRDS(availability, hs_rds)
fwrite(availability[is_hs2022 == TRUE], hs2022_csv)
saveRDS(availability[is_hs2022 == TRUE], hs2022_rds)

fwrite(availability_raw, file.path(out_dir, sprintf("comtrade_availability_raw_%s.csv", period_tag)))
fwrite(availability, file.path(out_dir, sprintf("comtrade_availability_country_year_flow_hs_%s.csv", period_tag)))
saveRDS(availability, file.path(out_dir, sprintf("comtrade_availability_country_year_flow_hs_%s.rds", period_tag)))
fwrite(availability[is_hs2022 == TRUE], file.path(out_dir, sprintf("comtrade_availability_country_year_flow_hs2022_%s.csv", period_tag)))
saveRDS(availability[is_hs2022 == TRUE], file.path(out_dir, sprintf("comtrade_availability_country_year_flow_hs2022_%s.rds", period_tag)))
fwrite(cache_status, file.path(out_dir, sprintf("comtrade_availability_cache_status_%s.csv", period_tag)))

cat("Years:", paste(range(years), collapse = "-"), "\n")
cat("Availability cache files already present:", cache_status[cached_before_run == TRUE, .N], "\n")
cat("Availability cache files refreshed this run:", nrow(cache_status), "\n")
cat("Rows raw:", nrow(availability_raw), "\n")
cat("Rows normalized:", nrow(availability), "\n")
cat("Rows HS 2022 (H6):", nrow(availability[is_hs2022 == TRUE]), "\n")
cat("Endpoint:", base_url, "\n")
cat("Output:", hs_csv, "\n")
