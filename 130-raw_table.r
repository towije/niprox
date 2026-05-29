# ------------------------------------------------------------------------------
# Raw table
# ------------------------------------------------------------------------------

library(data.table)

in_file <- file.path("data", "derived", "comtrade_hs2404_world_flows.rds")
out_dir <- file.path("data", "derived")

if (!file.exists(in_file)) {
  stop("Run 110-get_Comtrade.r first. Missing: ", in_file)
}

trade <- readRDS(in_file)
period_tag <- sprintf("%s_%s", min(trade$year, na.rm = TRUE), max(trade$year, na.rm = TRUE))

# Validate that all columns needed for one reporter-year-flow-HS row exist.
required_cols <- c(
  "reporter_code", "reporter_iso", "reporter_desc", "year", "flow_code",
  "flow_desc", "partner_code", "partner_iso", "partner_desc", "cmd_code",
  "cmd_desc", "primary_value_usd", "qty", "qty_unit_code", "qty_unit_abbr",
  "alt_qty", "alt_qty_unit_code", "alt_qty_unit_abbr", "net_weight_kg",
  "gross_weight_kg", "classification_code", "nomenclature", "partner2Code",
  "partner2ISO", "partner2Desc", "customsCode", "customsDesc", "motCode",
  "motDesc", "isQtyEstimated", "isAltQtyEstimated", "isNetWgtEstimated",
  "isGrossWgtEstimated", "cifvalue", "fobvalue", "is_reported", "is_aggregate"
)
missing_cols <- setdiff(required_cols, names(trade))
if (length(missing_cols)) {
  stop("Missing required columns in input: ", paste(missing_cols, collapse = ", "))
}

# Keep only total partner2/customs/mode-of-transport rows to avoid duplicate keys.
raw_table <- trade[
  partner_code == 0 &
    partner2Code == 0 &
    customsCode == "C00" &
    motCode == 0,
  .(
    reporter_code,
    reporter_iso,
    reporter_desc,
    year,
    flow_code,
    flow_desc,
    partner_code,
    partner_iso,
    partner_desc,
    cmd_code,
    cmd_desc,
    primary_value_usd,
    cif_value_usd = cifvalue,
    fob_value_usd = fobvalue,
    qty,
    qty_unit_code,
    qty_unit_abbr,
    alt_qty,
    alt_qty_unit_code,
    alt_qty_unit_abbr,
    net_weight_kg,
    gross_weight_kg,
    nomenclature,
    classification_code,
    partner2_code = partner2Code,
    partner2_iso = partner2ISO,
    partner2_desc = partner2Desc,
    customs_code = customsCode,
    customs_desc = customsDesc,
    mot_code = motCode,
    mot_desc = motDesc,
    is_qty_estimated = isQtyEstimated,
    is_alt_qty_estimated = isAltQtyEstimated,
    is_net_weight_estimated = isNetWgtEstimated,
    is_gross_weight_estimated = isGrossWgtEstimated,
    is_reported,
    is_aggregate
  )
]

# Standardize types before deriving product labels and unit values.
raw_table[, `:=`(
  year = as.integer(year),
  reporter_code = as.integer(reporter_code),
  partner_code = as.integer(partner_code),
  partner2_code = as.integer(partner2_code),
  mot_code = as.integer(mot_code),
  cmd_code = as.character(cmd_code),
  flow_code = as.character(flow_code),
  primary_value_usd = as.numeric(primary_value_usd),
  cif_value_usd = as.numeric(cif_value_usd),
  fob_value_usd = as.numeric(fob_value_usd),
  qty = as.numeric(qty),
  alt_qty = as.numeric(alt_qty),
  net_weight_kg = as.numeric(net_weight_kg),
  gross_weight_kg = as.numeric(gross_weight_kg)
)]

# Add product-scope labels and unit-value diagnostics.
raw_table[, `:=`(
  hs4 = substr(cmd_code, 1, 4),
  hs6 = cmd_code,
  product_scope = fifelse(
    cmd_code == "240412", "narrow_240412",
    fifelse(cmd_code %in% c("240411", "240412", "240419"), "core_240411_240412_240419", "broad_24049x")
  ),
  unit_value_qty = fifelse(!is.na(qty) & qty > 0, primary_value_usd / qty, NA_real_),
  unit_value_alt_qty = fifelse(!is.na(alt_qty) & alt_qty > 0, primary_value_usd / alt_qty, NA_real_),
  unit_value_net_weight = fifelse(!is.na(net_weight_kg) & net_weight_kg > 0, primary_value_usd / net_weight_kg, NA_real_)
)]

key_cols <- c("reporter_code", "year", "flow_code", "cmd_code")

# Stop early if the intended analytical key is not unique.
dup_keys <- raw_table[, .N, by = key_cols][N > 1]
if (nrow(dup_keys)) {
  duplicate_file <- file.path(out_dir, "comtrade_hs2404_raw_table_duplicate_keys.csv")
  fwrite(dup_keys, duplicate_file)
  fwrite(dup_keys, file.path(out_dir, sprintf("comtrade_hs2404_raw_table_duplicate_keys_%s.csv", period_tag)))
  stop("Raw table key is not unique. See ", duplicate_file)
}

setkeyv(raw_table, key_cols)
setcolorder(raw_table, c(
  key_cols,
  "reporter_iso", "reporter_desc", "flow_desc", "partner_code",
  "partner_iso", "partner_desc", "cmd_desc", "hs4", "hs6", "product_scope",
  setdiff(names(raw_table), c(
    key_cols, "reporter_iso", "reporter_desc", "flow_desc", "partner_code",
    "partner_iso", "partner_desc", "cmd_desc", "hs4", "hs6", "product_scope"
  ))
))

# Save stable outputs and range-stamped snapshots.
out_csv <- file.path(out_dir, "comtrade_hs2404_raw_table.csv")
out_rds <- file.path(out_dir, "comtrade_hs2404_raw_table.rds")
fwrite(raw_table, out_csv)
saveRDS(raw_table, out_rds)
fwrite(raw_table, file.path(out_dir, sprintf("comtrade_hs2404_raw_table_%s.csv", period_tag)))
saveRDS(raw_table, file.path(out_dir, sprintf("comtrade_hs2404_raw_table_%s.rds", period_tag)))

coverage <- raw_table[, .(
  n_rows = .N,
  n_reporters = uniqueN(reporter_code),
  value_usd = sum(primary_value_usd, na.rm = TRUE)
), by = .(year, flow_code)][order(year, flow_code)]
fwrite(coverage, file.path(out_dir, "comtrade_hs2404_raw_table_coverage.csv"))
fwrite(coverage, file.path(out_dir, sprintf("comtrade_hs2404_raw_table_coverage_%s.csv", period_tag)))

cat("Input rows:", nrow(trade), "\n")
cat("Raw table rows:", nrow(raw_table), "\n")
cat("Unique key:", raw_table[, all(.N == 1), by = key_cols][, all(V1)], "\n")
cat("Output:", out_csv, "\n")
