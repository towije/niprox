# NIPROX

Proxy indicator of the market dynamics of modern nicotine products based on UN Comtrade HS 2022 heading 2404.

## Scope

The pipeline downloads and processes annual UN Comtrade data for HS 2404 subheadings:

- `240411`
- `240412`
- `240419`
- `240491`
- `240492`
- `240499`

It constructs single-code proxies, a `core` basket (`240411`, `240412`, `240419`), and a `broad` basket covering all six HS 2404 subheadings.

## Pipeline

Run the scripts in order:

```sh
Rscript 100-availability_list.r
Rscript 110-get_Comtrade.r
Rscript 130-raw_table.r
Rscript 140-cleanig.r
Rscript 150-proxies_v.r
Rscript 155_deflate_values.r
Rscript 160_dynamics.r
Rscript 180_flow_sensitivity.r
```

The default year range starts in 2022 and ends in the current calendar year. Override it without editing code:

```sh
COMTRADE_START_YEAR=2022 COMTRADE_END_YEAR=2025 Rscript 100-availability_list.r
COMTRADE_START_YEAR=2022 COMTRADE_END_YEAR=2025 Rscript 110-get_Comtrade.r
```

## Data

The `data/` directory is intentionally excluded from Git. Scripts write stable outputs such as:

- `data/derived/comtrade_hs2404_raw_table.rds`
- `data/derived/comtrade_hs2404_clean_for_proxy.rds`
- `data/derived/comtrade_hs2404_proxies_long.rds`
- `data/derived/comtrade_hs2404_proxies_long_deflated.rds`
- `data/derived/comtrade_hs2404_dynamics_long.rds`
- `data/derived/comtrade_hs2404_flow_sensitivity_long.rds`
- `data/derived/comtrade_hs2404_exporter_rank_total.csv`
- `data/derived/comtrade_hs2404_re_export_hub_rank.csv`

Raw Comtrade JSON cache files are also stored under `data/` and are not versioned.

## Optional Literature And Production Inputs

The flow sensitivity module can use manually curated inputs:

- `config/snp_producer_countries_literature.csv` for literature-identified producer countries.
- `config/snp_production_data.csv` for production values or volumes where available.

If production data are supplied, the pipeline also computes an apparent consumption indicator:

```text
imports + domestic production - exports - re-exports
```

## Documentation

See `doc/proxy indicator of the market dynamics of modern nicotine products.md` for the methodological note.
