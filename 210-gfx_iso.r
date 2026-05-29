# | `240411` | Products containing tobacco or reconstituted tobacco, intended for inhalation without combustion                      |
# | `240412` | Products containing nicotine, other than tobacco or reconstituted tobacco, intended for inhalation without combustion |
# | `240419` | Products containing tobacco or nicotine substitutes, intended for inhalation without combustion                       |
# | `240491` | Products intended for oral nicotine intake                                                                            |
# | `240492` | Products intended for transdermal nicotine intake                                                                     |
# | `240499` | Other nicotine intake products not elsewhere specified  |

# Load project helpers, dynamics output and the table helper.
source("000-header.R")
d1 <- readRDS("data/derived/comtrade_hs2404_dynamics_long.rds")
source("200_make_real_index_table.r")

# ------------------------------------------------------------------------------
# Global import value
# ------------------------------------------------------------------------------
# Quick exploratory checks for the latest global import values.
d1[value_usd == max(value_usd), reporter_iso]
global_pouches <- d1[
  year == max(year) & flow_code == "M" & proxy == "240491",
  .(reporter_iso, year, value_usd)
]
fen0(global_pouches[, sum(value_usd)])


# Build example reporting tables for Poland.
tpol <- make_real_index_table(d1, "POL")
make_real_index_table(d1, "POL", product_proxy = "240412")

nnames(tpol)


# Plot nominal and real values for one ISO/product proxy.
p1 <- function(iso, prox) {
  dx <- make_real_index_table(d1, iso, product_proxy = prox)
  texty <- dx[, mean(value_usd_real_2022)]
  ggplot(dx, aes(x = year)) +
    geom_line(aes(y = value_usd)) +
    geom_line(aes(y = value_usd_real_2022)) +
    geom_text(
      y = texty,
      aes(
        label = paste(flow_desc, index_2022_100, real_index_2022_100, sep = "\n")
      )
    ) +
    labs(
      title = paste(iso, prox),
      x = NULL,
      y = "USD"
    ) +
    scale_y
  theme_kac()
}

p1("POL", "240412")
