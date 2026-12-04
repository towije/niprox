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

### Incremental updates

Run `100-availability_list.r` followed by `110-get_Comtrade.r` to update the
database. Script 100 refreshes availability for every year in the selected range.
Script 110 downloads missing reporter-years and refreshes cached reporter-years
when either `lastReleased` or `datasetChecksum` differs. Unchanged responses,
including valid empty responses, are reused locally. Derived tables are rebuilt
from these caches; run the remaining pipeline scripts to update the analysis.

Version metadata is saved inside each trade JSON response. On the first update,
script 100 preserves the old availability in `*.baseline.json` files. Script 110
uses those snapshots to identify unchanged legacy caches when the snapshot
predates the cached download. If the version cannot be established (including
missing metadata), that reporter-year is downloaded again. Keep the baseline
files until all legacy caches have been processed.

Failed requests stop the run without replacing the affected cache. Each successful
download is saved immediately, so rerunning resumes from the remaining work.
The request-status CSV reports `reused`, `downloaded`, or `refreshed` per
reporter-year. Use the full year range to rebuild the complete derived database:
year overrides also restrict the rows written to the stable derived outputs.

Offline regression checks: `Rscript tests/test_comtrade_incremental.R`.

## Nicotine vaping extract

After step 160, run `Rscript 220_extract_vaping.r` to extract HS 240412 imports
for all available countries/territories and years. The script writes
`data/derived/vaping_nicotine_240412_M.csv` and `.rds`, with one row per
reporter-year. It includes the real index (2022 = 100), nominal USD value,
value in 2022 USD, nominal index, and quality/status fields. Source precision
and missing values are preserved; unreported country-years are not filled
with zeros. Pass `X`, `RM`, `RX`, or `ALL` as a command-line argument to select
other flows; `ALL` produces one row per reporter-year-flow.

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
