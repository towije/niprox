# ------------------------------------------------------------------------------
# Output for ISO
# ------------------------------------------------------------------------------

library(data.table)

# Extract one country/product/flow series from the long dynamics table.
make_real_index_table <- function(
  dt, iso, product_proxy = "240412", flow = "M"
) {
  out <- dt[
    reporter_iso == iso &
      proxy == product_proxy &
      flow_code == flow,
    .(
      reporter_iso,
      reporter_desc,
      flow_code,
      flow_desc,
      proxy,
      year,
      value_usd,
      value_usd_real_2022,
      index_2022_100,
      real_index_2022_100,
      real_yoy_pct_change,
      usd_cpi_adjustment_status
    )
  ][order(year)]

  # Round values for direct reporting rather than analytical reuse.
  out[, `:=`(
    value_usd = round(value_usd, 0),
    value_usd_real_2022 = round(value_usd_real_2022, 0),
    index_2022_100 = round(index_2022_100, 1),
    real_index_2022_100 = round(real_index_2022_100, 1),
    real_yoy_pct_change = round(100 * real_yoy_pct_change, 1)
  )]

  # Rename the percentage-change field so the unit is explicit in tables.
  setnames(out, "real_yoy_pct_change", "real_yoy_pct_change_pct")
  out[]
}
