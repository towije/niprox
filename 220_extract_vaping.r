# ------------------------------------------------------------------------------
# Nicotine vaping products: all available reporter-years from the final output.
# Run from the project directory: Rscript 220_extract_vaping.r
# Optional flow: Rscript 220_extract_vaping.r X (or RM, RX, ALL).
# HS 240412 is the project's nicotine vaping proxy, not a hardware category.
# ------------------------------------------------------------------------------

library(data.table)

args <- commandArgs(trailingOnly = TRUE)
selected_flow <- if (length(args)) toupper(args[1L]) else "M"
if (length(args) > 1L || !selected_flow %in% c("M", "X", "RM", "RX", "ALL")) {
  stop("Usage: Rscript 220_extract_vaping.r [M|X|RM|RX|ALL]")
}

in_file <- file.path("data", "derived", "comtrade_hs2404_dynamics_long.rds")
if (!file.exists(in_file)) stop("Run 160_dynamics.r first. Missing: ", in_file)
dynamics <- as.data.table(readRDS(in_file))

# Keep source precision and quality flags. Missing indices are not zeros and
# do not exclude countries without a positive 2022 base. Do not invent rows
# for unreported years or impose a fixed year range.
output_cols <- c(
  "reporter_code", "reporter_iso", "reporter_desc", "year",
  "flow_code", "flow_desc", "proxy", "real_index_2022_100",
  "value_usd_real_2022", "value_usd", "index_2022_100",
  "has_2022_base", "dynamics_status", "usd_cpi_adjustment_status",
  "code_coverage", "n_warning_rows", "n_any_anomaly_rows"
)
missing_cols <- setdiff(output_cols, names(dynamics))
if (length(missing_cols)) {
  stop("Missing input columns: ", paste(missing_cols, collapse = ", "))
}

vaping <- dynamics[
  proxy == "240412" & (selected_flow == "ALL" | flow_code == selected_flow),
  ..output_cols
]
if (!nrow(vaping)) stop("No nicotine vaping data for flow: ", selected_flow)
if (anyDuplicated(vaping[, .(reporter_code, year, flow_code)])) {
  stop("Duplicate reporter-year-flow rows in input; extraction stopped.")
}
setorder(vaping, reporter_iso, reporter_code, year, flow_code)

out_stem <- file.path("data", "derived", paste0("vaping_nicotine_240412_", selected_flow))
fwrite(vaping, paste0(out_stem, ".csv"), na = "NA")
saveRDS(vaping, paste0(out_stem, ".rds"))

cat("Source:", in_file, "\n")
cat("Product: nicotine vaping proxy (HS 240412); flow:", selected_flow, "\n")
cat("Countries/territories:", uniqueN(vaping$reporter_code), "\n")
cat("Years:", paste(sort(unique(vaping$year)), collapse = ", "), "\n")
cat("Rows:", nrow(vaping), "\n")
print(vaping[, .(
  n_reporters = uniqueN(reporter_code),
  n_with_real_index = sum(!is.na(real_index_2022_100))
), by = .(year, flow_code)][order(year, flow_code)])
cat("Output:", paste0(out_stem, ".csv"), "\n")
cat("Output:", paste0(out_stem, ".rds"), "\n")
