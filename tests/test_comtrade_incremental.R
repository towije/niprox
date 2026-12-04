# Offline checks of the production cache functions; no project data are changed.
library(data.table)
library(jsonlite)
root <- getwd()
load_functions <- function(file, env) {
  for (expr in parse(file)) {
    if (is.call(expr) && identical(expr[[1]], as.name("<-")) &&
        is.call(expr[[3]]) && identical(expr[[3]][[1]], as.name("function"))) {
      eval(expr, env)
    }
  }
}
sandbox <- tempfile("comtrade-test-")
dir.create(sandbox)
run_tests <- function() {
  setwd(sandbox)
  on.exit(setwd(root))
  e <- new.env()
  load_functions(file.path(root, "100-availability_list.r"), e)
  e$raw_dir <- "data/raw/comtrade"
  dir.create(e$raw_dir, recursive = TRUE)
  e$type_code <- "C"; e$freq_code <- "A"; e$cl_code <- "HS"
  e$comtrade_key <- ""; e$base_url <- "offline"
  old <- list(data = data.frame(reporterCode = 616, classificationCode = "H6",
                               lastReleased = "2026-01-01", datasetChecksum = 1), error = "")
  new <- old
  new$data$datasetChecksum <- 2
  cache <- file.path(e$raw_dir, "availability_C_A_HS_2025.json")
  write_json(old, cache, auto_unbox = TRUE)
  e$fetch_json <- function(...) new
  e$read_availability_year(2025)
  baseline <- sub("\\.json$", ".baseline.json", cache)
  stopifnot(fromJSON(cache)$data$datasetChecksum == 2,
            fromJSON(baseline)$data$datasetChecksum == 1)
  e$read_availability_year(2025)
  stopifnot(fromJSON(baseline)$data$datasetChecksum == 1)
  before <- readLines(cache)
  e$fetch_json <- function(...) list(error = "API failure", data = NULL)
  stopifnot(inherits(try(e$read_availability_year(2025), silent = TRUE), "try-error"),
            identical(before, readLines(cache)))

  load_functions(file.path(root, "110-get_Comtrade.r"), e)
  e$raw_dir <- "data/raw/comtrade/hs2404"
  dir.create(e$raw_dir)
  e$hs2022_code <- "H6"; e$partner_world <- "0"
  e$cmd_codes <- "240411"; e$flow_codes <- c("M", "X")
  e$request_pause <- 0
  e$request_plan <- data.table(reporter_code = 616L, year = 2025L,
                              lastReleased = "2026-01-01", datasetChecksum = "1",
                              action = NA_character_)
  calls <- 0L
  e$fetch_json <- function(...) {
    calls <<- calls + 1L
    list(data = data.frame(primaryValue = 10), error = "")
  }
  read_trade <- function() e$read_trade_reporter_year(616L, 2025L)
  read_trade()
  stopifnot(calls == 1L, e$request_plan$action == "downloaded")
  read_trade()
  stopifnot(calls == 1L, e$request_plan$action == "reused")
  e$request_plan[, datasetChecksum := "2"]
  read_trade()
  stopifnot(calls == 2L, e$request_plan$action == "refreshed")
  e$request_plan[, lastReleased := "2026-02-01"]
  read_trade()
  stopifnot(calls == 3L)
  trade_cache <- file.path(e$raw_dir, e$cache_name(616L, 2025L))
  before <- readLines(trade_cache)
  e$request_plan[, datasetChecksum := "3"]
  e$fetch_json <- function(...) stop("Network failure")
  stopifnot(inherits(try(read_trade(), silent = TRUE), "try-error"),
            identical(before, readLines(trade_cache)))
  # A valid empty response is also cached and reused.
  e$fetch_json <- function(...) { calls <<- calls + 1L; list(data = list(), error = "") }
  stopifnot(nrow(read_trade()) == 0L)
  count <- calls
  stopifnot(nrow(read_trade()) == 0L, calls == count)
  # Legacy cache matching the preserved availability needs no download.
  write_json(list(data = data.frame(primaryValue = 12), error = ""),
             trade_cache, auto_unbox = TRUE)
  e$request_plan[, `:=`(lastReleased = "2026-01-01", datasetChecksum = "1")]
  read_trade()
  stopifnot(calls == count, e$request_plan$action == "reused",
            !is.null(fromJSON(trade_cache)$niprox_cache_version))
  # Unknown legacy version must be fetched once.
  unlink(baseline)
  write_json(list(data = list(), error = ""), trade_cache, auto_unbox = TRUE)
  read_trade()
  stopifnot(calls == count + 1L)
  read_trade()
  stopifnot(calls == count + 1L)
  stopifnot(!e$version_matches(NULL, list(lastReleased = "x", datasetChecksum = "1")))
  cat("All incremental Comtrade cache checks passed.\n")
}
tryCatch(run_tests(), finally = unlink(sandbox, recursive = TRUE))
