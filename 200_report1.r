source("000-header.R")

d1 <- readRDS("data/derived/comtrade_hs2404_dynamics_long_2022_2025.rds")
nnames(d1)
head(d1)

d1[cmd_code == "240412"]

d1[, unique(reporter_iso)]

d1[, fr(dynamics_status)]
