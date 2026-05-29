# Proxy indicator of the market dynamics of modern nicotine product

## Methods

### Data sources

This study developed a proxy indicator of the market dynamics of modern nicotine products using international trade statistics from the United Nations Comtrade Database (UN Comtrade) [1]. UN Comtrade served as the primary source of annual trade values and quantities, while the World Integrated Trade Solution (WITS) platform was used as a supplementary layer for verifying data availability, nomenclature consistency, metadata, and completeness across countries and years.

The analysis was restricted to the Harmonized System (HS) 2022 nomenclature because HS heading 2404, covering modern nicotine products, was introduced in HS 2022. The study covered the years 2022–2025. Data availability was assessed separately for each reporting country, year, trade flow, and nomenclature version.

The analytical dataset was organized as a country–year–product–flow panel, where the reporting country represented the target market and the trading partner was defined as “World”.

### Product definitions

The study focused on HS heading 2404, which includes products intended for nicotine intake without combustion. The following HS 2022 six-digit subheadings were included:

#### HS code	Description

| HS code  | Description                                                                                                           |
| -------- | --------------------------------------------------------------------------------------------------------------------- |
| `240411` | Products containing tobacco or reconstituted tobacco, intended for inhalation without combustion                      |
| `240412` | Products containing nicotine, other than tobacco or reconstituted tobacco, intended for inhalation without combustion |
| `240419` | Products containing tobacco or nicotine substitutes, intended for inhalation without combustion                       |
| `240491` | Products intended for oral nicotine intake                                                                            |
| `240492` | Products intended for transdermal nicotine intake                                                                     |
| `240499` | Other nicotine intake products not elsewhere specified                                                                |

Three alternative proxy definitions were constructed:

1. Narrow proxy: individual product categories separately (6 items);
2. Core proxy: HS 240411, 240412, and 240419;
3. Broad proxy: all HS 2404 subheadings (240411, 240412, 240419, 240491, 240492, and 240499).

Additionally, the full HS heading 2404 was retained for validation purposes, while HS headings 2402 and 2403 were optionally used as benchmarks representing the traditional tobacco market.

### Market proxy construction

The principal market indicator was defined as the annual import value in current US dollars reported by the importing country from partner “World”. Imports were selected as the primary proxy for market size because they more closely reflect domestic product availability and market absorption than exports, which may capture production hubs, re-exports, or contract manufacturing unrelated to domestic consumption.

For country `c`, year `t` 
import `M`, export `X`, re-import `RM`, re-export `RX`
the basic market proxy `V` was defined as:

$$
V_{ct}^{\mathrm{proxy}} = M_{ct}^{\mathrm{USD}}
$$

Market dynamics were measured using both logarithmic annual growth `G` and indexed growth relative to the 2022 baseline:

$$
G_{ct}=\log(1+V_{ct}^\mathrm{proxy})-
\log(1+V_{c,t-1}^\mathrm{proxy})
$$

$$
index_{ct}=100\times\frac{V_{ct}^\mathrm{proxy}}
{V_{c,2022}^\mathrm{proxy}}
$$

To facilitate cross-country comparisons, additional normalization measures were calculated, per capita `PC` and share tobacco `ST`:

$$
PC_{ct}=\frac{V_{ct}^\mathrm{proxy}}{population_{ct}}
$$

$$
ST_{ct}=\frac{
  M_{ct}^{2404}}
  {M_{ct}^{2402}
  +M_{ct}^{2403}
  +M_{ct}^{2404}}
$$

The main outcome indicators included:

* import values for all products in heading 2404, listed separately;
* import value for the broader HS 2404 basket;
* year-on-year growth in imports;
* indexed growth relative to 2022;
* per-capita import value; and
* the share of HS 2404 products within the broader nicotine-product market.

### Treatment of quantities and unit values

Trade value `TW` in current US dollars was retained as the nominal analytical measure. A parallel real-value measure was added by deflating current USD values with the annual average US CPI (`CPIAUCSL`) and expressing values in constant 2022 USD:

$$
TW_{2022}^\mathrm{realUSD} = 
\frac{
  \mathrm{value\_usd}}
{\mathrm{US\_CPI}_t / \mathrm{US\_CPI}_{2022}
}
$$

The nominal series captures the current-dollar value of reported trade, while the real series is preferred for interpreting market dynamics net of US-dollar inflation. Reported quantities and net weights were used only as supplementary validation indicators because countries may report HS 2404 products using heterogeneous quantity units. In addition, changes in product mix may substantially alter unit prices without corresponding changes in physical consumption volumes.

Quantity-based indicators were therefore used only after verifying:

1. stability of quantity units within country-product series;
2. absence of extreme jumps in unit values; and
3. directional consistency between quantity and value trends.

Proxy-level unit values were calculated using reported quantities, alternative quantities, and net weight measures where available.

### Data completeness and mirror statistics

Because reporting for 2025 may remain incomplete for some countries at the time of extraction, each country-year observation was assigned an availability status:

* complete,
* partial,
* missing, or
* mirror-only.

For countries lacking reporter-side import statistics, an alternative mirror estimate was constructed using partner-reported exports `E` to the target country:

$$
M_{ct}^\mathrm{mirror}=\sum E_c
$$

Mirror statistics were maintained as a separate analytical series and were not automatically merged with reporter-declared import data.

### Data processing pipeline

The analytical pipeline consisted of the following stages:

1. Retrieval of availability metadata for country–year–flow combinations under HS 2022;
2. Extraction of annual UN Comtrade data for 2022–2025 covering imports, exports, re-imports, and re-exports for the selected HS 2404 subheadings;
3. Construction of a raw country–year–flow–HS-code table without prior aggregation;
4. Detection and flagging of anomalies, including missing values, zero-value records with positive quantities, abrupt unit-value changes, and quantity-unit inconsistencies;
5. Aggregation into the narrow, core, and broad proxy definitions;
6. Deflation of nominal current USD values into constant 2022 USD using US CPI;
7. Computation of nominal and real logarithmic growth indicators and 2022-based indices;
8. Construction of flow-specific sensitivity indicators, including imports, exports, re-imports, re-exports, and net imports;
9. Export-based ranking of possible producer/exporter countries and re-export hub checks;
10. Optional integration of literature-based producer country lists and production data;
11. Separate reporting of complete and partial 2025 observations; and
12. Benchmarking against HS 2402 and HS 2403 to evaluate whether growth in HS 2404 reflected structural substitution away from traditional tobacco products.

### Derived analytical dataset

The final analytical dataset consisted of a longitudinal country-year-flow-proxy panel including:

* trade values in current USD;
* trade values in constant 2022 USD;
* logarithmic transformations;
* lagged values;
* year-on-year percentage and logarithmic changes;
* 2022 baseline indices;
* proxy code coverage metrics;
* anomaly and warning counts; and
* quantity- and weight-based unit-value indicators.

#### Flow sensitivity

Reporter-side imports remain the main market availability proxy. Exports, re-imports, and re-exports are retained as separate checks. A net import sensitivity indicator is calculated as:

$$
M^{\mathrm{net}} = M - RM
$$

Where production data `DP` are available, an apparent consumption `AC` indicator can be calculated as:

$$
AC = M + DP - X - RX
$$

These measures enabled both cross-sectional and longitudinal analyses of the emerging global market for modern nicotine products.

### Precessing

#### Raw table
- Input rows: 28618 
- Raw table rows: 2788 
- Unique key: TRUE 
- Output: data/derived/comtrade_hs2404_raw_table.csv 

#### Cleaning

- Input rows: 2788 
- Flagged rows: 2788 
- Rows with any anomaly: 1154 
- Rows with critical anomaly: 0 
- Clean rows for value proxy: 2788 
- Output: data/derived/comtrade_hs2404_flagged.csv 

#### Proxy

- Input rows: 2788 
- Proxy rows: 4182 
- Output: data/derived/comtrade_hs2404_proxies_long.csv 

#### Deflation

- Input proxy rows: 4182 
- Deflated proxy rows: 4182 
- Base year: 2022 
- Output: data/derived/comtrade_hs2404_proxies_long_deflated.csv 

#### Dynamics
- Input proxy rows: 4182 
- Dynamics rows: 4182 
- Import dynamics rows: 2342 
- Output: data/derived/comtrade_hs2404_dynamics_long.csv 

#### Flow sensitivity

- Input dynamics rows: 4182 
- Flow wide rows: 2423 
- Sensitivity indicator rows: 6524 
- Exporter rank rows: 553 
- Output: data/derived/comtrade_hs2404_flow_sensitivity_long.csv 


### Data dictionary 

for `data/derived/comtrade_hs2404_dynamics_long.rds`.

| Variable                    | Description                                                                                      |
| --------------------------- | ------------------------------------------------------------------------------------------------ |
| `reporter_code`             | UN Comtrade numeric code of the reporting country/economy.                                       |
| `reporter_iso`              | ISO alpha-3 code of the reporting country/economy.                                               |
| `reporter_desc`             | Name of the reporting country/economy.                                                           |
| `year`                      | Reference year, 2022-2025.                                                                       |
| `flow_code`                 | Trade flow code: `M` import, `X` export, `RM` re-import, `RX` re-export.                         |
| `flow_desc`                 | Text description of the trade flow.                                                              |
| `proxy`                     | Product proxy identifier: single HS code (`240411`, `240412`, etc.) or basket (`core`, `broad`). |
| `proxy_codes`               | HS codes included in the proxy.                                                                  |
| `value_usd`                 | Trade value in current USD, summed across codes included in the proxy.                           |
| `value_usd_log1p`           | `log(1 + value_usd)`. Main transformed level used for dynamics.                                  |
| `value_usd_lag`             | Previous observed year’s `value_usd` within the same reporter-flow-proxy series.                 |
| `yoy_log1p_change`          | Year-on-year change in `log(1 + value_usd)`.                                                     |
| `yoy_pct_change`            | Year-on-year percent change: `value_usd / value_usd_lag - 1`, only when lag is positive.         |
| `value_usd_2022`            | Baseline 2022 value for the same reporter-flow-proxy series.                                     |
| `index_2022_100`            | Index with 2022 equal to 100: `100 * value_usd / value_usd_2022`.                                |
| `log1p_change_from_2022`    | Difference between current `log(1 + value_usd)` and 2022 `log(1 + value_usd)`.                   |
| `has_2022_base`             | Whether the reporter-flow-proxy series has a positive 2022 baseline.                             |
| `dynamics_status`           | Status of the observation: `base_2022`, `indexed_to_2022`, or `no_2022_base`.                    |
| `n_codes_expected`          | Number of HS codes expected in the proxy definition.                                             |
| `n_codes_present`           | Number of HS codes actually present in the data for this observation.                            |
| `code_coverage`             | `n_codes_present / n_codes_expected`.                                                            |
| `codes_present`             | Comma-separated list of HS codes present in the observation.                                     |
| `qty`                       | Sum of reported primary quantity, if available.                                                  |
| `alt_qty`                   | Sum of alternative quantity, if available.                                                       |
| `net_weight_kg`             | Sum of net weight in kilograms, if available.                                                    |
| `n_rows`                    | Number of raw HS-code rows used to build the proxy observation.                                  |
| `n_warning_rows`            | Number of component rows with non-critical warning flags.                                        |
| `n_any_anomaly_rows`        | Number of component rows with any anomaly or warning flag.                                       |
| `n_unit_value_outlier_rows` | Number of component rows flagged for unit value outliers or jumps.                               |
| `n_unit_change_rows`        | Number of component rows flagged for changes in reported quantity units.                         |
| `unit_value_qty`            | Proxy-level value per primary quantity unit: `value_usd / qty`.                                  |
| `unit_value_alt_qty`        | Proxy-level value per alternative quantity unit: `value_usd / alt_qty`.                          |
| `unit_value_net_weight`     | Proxy-level value per kilogram: `value_usd / net_weight_kg`.                                     |
| `value_usd_log1p_lag`       | Previous observed year’s `log(1 + value_usd)` within the same series.                            |
| `value_usd_log1p_2022`      | Baseline 2022 `log(1 + value_usd)` for the same series.                                          |

### Data dictionaries for flow sensitivity module

#### `data/derived/comtrade_hs2404_flow_sensitivity_long.csv`

Long-format table of alternative flow-based indicators. It keeps reporter-side imports as the main market availability proxy and adds exports, re-exports, re-imports, net imports, and optionally apparent consumption where production data are available.

| Variable                    | Description                                                                                                                                                                                         |
| --------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `reporter_code`             | UN Comtrade numeric code of the reporting country/economy.                                                                                                                                          |
| `proxy`                     | Product proxy identifier: single HS code (`240411`, `240412`, etc.) or basket (`core`, `broad`).                                                                                                    |
| `indicator`                 | Flow-based indicator name: `import_based_availability`, `net_import_availability`, `export_producer_signal`, `re_export_hub_signal`, `re_import_signal`, or `apparent_consumption_with_production`. |
| `reporter_iso`              | ISO alpha-3 code of the reporting country/economy.                                                                                                                                                  |
| `reporter_desc`             | Name of the reporting country/economy.                                                                                                                                                              |
| `year`                      | Reference year.                                                                                                                                                                                     |
| `proxy_codes`               | HS codes included in the proxy.                                                                                                                                                                     |
| `indicator_role`            | Analytical role of the indicator, e.g. main market proxy, sensitivity proxy, producer/exporter check, or trade-hub check.                                                                           |
| `value_usd`                 | Indicator value in current USD.                                                                                                                                                                     |
| `value_usd_real_2022`       | Indicator value in constant 2022 USD.                                                                                                                                                               |
| `note`                      | Short explanation of how the indicator was constructed.                                                                                                                                             |
| `value_usd_log1p`           | `log(1 + value_usd)` where the value is non-negative.                                                                                                                                               |
| `value_usd_real_2022_log1p` | `log(1 + value_usd_real_2022)` where the value is non-negative.                                                                                                                                     |
| `value_usd_lag`             | Previous observed year’s current-USD indicator value within reporter-proxy-indicator series.                                                                                                        |
| `value_usd_real_2022_lag`   | Previous observed year’s real-USD indicator value within reporter-proxy-indicator series.                                                                                                           |
| `yoy_pct_change`            | Year-on-year percent change in current USD, when the lag is positive.                                                                                                                               |
| `real_yoy_pct_change`       | Year-on-year percent change in constant 2022 USD, when the lag is positive.                                                                                                                         |
| `value_usd_2022`            | 2022 baseline for the same reporter-proxy-indicator series in current USD.                                                                                                                          |
| `value_usd_real_2022_base`  | 2022 baseline for the same reporter-proxy-indicator series in constant 2022 USD.                                                                                                                    |
| `index_2022_100`            | Current-USD index with 2022 equal to 100.                                                                                                                                                           |
| `real_index_2022_100`       | Constant-2022-USD index with 2022 equal to 100.                                                                                                                                                     |

#### `data/derived/comtrade_hs2404_flow_values_wide.csv`

Wide-format country-year-proxy table containing all four reporter-side trade flows and sensitivity calculations.

| Variable                                   | Description                                                                                                          |
| ------------------------------------------ | -------------------------------------------------------------------------------------------------------------------- |
| `reporter_iso`                             | ISO alpha-3 code of the reporting country/economy.                                                                   |
| `year`                                     | Reference year.                                                                                                      |
| `proxy`                                    | Product proxy identifier.                                                                                            |
| `reporter_code`                            | UN Comtrade numeric code of the reporting country/economy.                                                           |
| `reporter_desc`                            | Name of the reporting country/economy.                                                                               |
| `proxy_codes`                              | HS codes included in the proxy.                                                                                      |
| `value_usd_M`                              | Import value in current USD.                                                                                         |
| `value_usd_RM`                             | Re-import value in current USD.                                                                                      |
| `value_usd_RX`                             | Re-export value in current USD.                                                                                      |
| `value_usd_X`                              | Export value in current USD.                                                                                         |
| `value_usd_real_2022_M`                    | Import value in constant 2022 USD.                                                                                   |
| `value_usd_real_2022_RM`                   | Re-import value in constant 2022 USD.                                                                                |
| `value_usd_real_2022_RX`                   | Re-export value in constant 2022 USD.                                                                                |
| `value_usd_real_2022_X`                    | Export value in constant 2022 USD.                                                                                   |
| `code_coverage_M`                          | Product-code coverage for imports.                                                                                   |
| `code_coverage_RM`                         | Product-code coverage for re-imports.                                                                                |
| `code_coverage_RX`                         | Product-code coverage for re-exports.                                                                                |
| `code_coverage_X`                          | Product-code coverage for exports.                                                                                   |
| `import_value_usd`                         | Alias for `value_usd_M`. Main market availability proxy.                                                             |
| `export_value_usd`                         | Alias for `value_usd_X`. Used as producer/exporter signal.                                                           |
| `re_import_value_usd`                      | Alias for `value_usd_RM`.                                                                                            |
| `re_export_value_usd`                      | Alias for `value_usd_RX`. Used as trade-hub signal.                                                                  |
| `import_value_usd_real_2022`               | Import value in constant 2022 USD.                                                                                   |
| `export_value_usd_real_2022`               | Export value in constant 2022 USD.                                                                                   |
| `re_import_value_usd_real_2022`            | Re-import value in constant 2022 USD.                                                                                |
| `re_export_value_usd_real_2022`            | Re-export value in constant 2022 USD.                                                                                |
| `re_export_assumed_zero`                   | `TRUE` when imports are present but re-exports are missing and therefore treated as zero in net import calculations. |
| `has_import`                               | Whether the import flow is observed.                                                                                 |
| `has_re_export`                            | Whether the re-export flow is observed.                                                                              |
| `has_export`                               | Whether the export flow is observed.                                                                                 |
| `has_re_import`                            | Whether the re-import flow is observed.                                                                              |
| `net_import_value_usd`                     | Imports minus re-exports in current USD. Missing re-exports are treated as zero when imports are present.            |
| `net_import_value_usd_real_2022`           | Imports minus re-exports in constant 2022 USD.                                                                       |
| `re_export_share_of_imports`               | Re-export value divided by import value, when both are observed and imports are positive.                            |
| `net_import_negative`                      | `TRUE` when re-exports exceed imports.                                                                               |
| `trade_hub_flag`                           | `TRUE` when `re_export_share_of_imports >= 0.25`.                                                                    |
| `production_value_usd`                     | Optional domestic production value from `config/snp_production_data.csv`.                                            |
| `production_value_usd_real_2022`           | Optional domestic production value in constant 2022 USD.                                                             |
| `production_source_short`                  | Short source label for production data.                                                                              |
| `production_source_url`                    | Source URL for production data.                                                                                      |
| `production_notes`                         | Notes on the production data.                                                                                        |
| `apparent_consumption_value_usd`           | `imports + domestic production - exports - re-exports`, calculated only where production data are available.         |
| `apparent_consumption_value_usd_real_2022` | Apparent consumption in constant 2022 USD.                                                                           |

#### `data/derived/comtrade_hs2404_exporter_rank_total.csv`

Exporter/producer signal ranked over all available years.

| Variable                     | Description                                                           |
| ---------------------------- | --------------------------------------------------------------------- |
| `reporter_iso`               | ISO alpha-3 code of the reporting country/economy.                    |
| `reporter_desc`              | Name of the reporting country/economy.                                |
| `proxy`                      | Product proxy identifier.                                             |
| `export_value_usd`           | Sum of export values across all available years in current USD.       |
| `export_value_usd_real_2022` | Sum of export values across all available years in constant 2022 USD. |
| `years_with_exports`         | Number of years in which exports are observed.                        |
| `export_rank_total`          | Rank within each proxy, ordered by total real export value.           |

#### `data/derived/comtrade_hs2404_exporter_rank_latest.csv`

Exporter/producer signal ranked in the latest available year for each proxy.

| Variable                     | Description                                                       |
| ---------------------------- | ----------------------------------------------------------------- |
| `reporter_iso`               | ISO alpha-3 code of the reporting country/economy.                |
| `reporter_desc`              | Name of the reporting country/economy.                            |
| `proxy`                      | Product proxy identifier.                                         |
| `latest_year`                | Latest year available for the proxy in the export indicator.      |
| `export_value_usd`           | Export value in current USD in the latest available year.         |
| `export_value_usd_real_2022` | Export value in constant 2022 USD in the latest available year.   |
| `export_rank_latest`         | Rank within each proxy, ordered by latest-year real export value. |

#### `data/derived/comtrade_hs2404_re_export_hub_rank.csv`

Country-year-proxy table for identifying possible re-export hubs.

| Variable                     | Description                                        |
| ---------------------------- | -------------------------------------------------- |
| `reporter_iso`               | ISO alpha-3 code of the reporting country/economy. |
| `reporter_desc`              | Name of the reporting country/economy.             |
| `year`                       | Reference year.                                    |
| `proxy`                      | Product proxy identifier.                          |
| `import_value_usd`           | Reporter-side imports from World in current USD.   |
| `re_export_value_usd`        | Reporter-side re-exports to World in current USD.  |
| `net_import_value_usd`       | Imports minus re-exports in current USD.           |
| `re_export_share_of_imports` | Re-exports divided by imports.                     |
| `trade_hub_flag`             | `TRUE` when `re_export_share_of_imports >= 0.25`.  |

#### `data/derived/comtrade_hs2404_producer_literature_validation.csv`

Validation table joining export-based rankings to the optional literature-based producer country list.

| Variable                     | Description                                                                 |
| ---------------------------- | --------------------------------------------------------------------------- |
| `reporter_iso`               | ISO alpha-3 code of the reporting country/economy.                          |
| `reporter_desc`              | Name of the reporting country/economy from Comtrade.                        |
| `proxy`                      | Product proxy identifier. This validation currently uses the `broad` proxy. |
| `export_value_usd`           | Total export value in current USD.                                          |
| `export_value_usd_real_2022` | Total export value in constant 2022 USD.                                    |
| `years_with_exports`         | Number of years with observed exports.                                      |
| `export_rank_total`          | Export-based rank within the broad proxy.                                   |
| `producer_country_name`      | Producer country name from the literature template, if supplied.            |
| `product_scope`              | Product scope covered by the literature source.                             |
| `source_short`               | Short citation/source label.                                                |
| `source_url`                 | URL or persistent identifier for the source.                                |
| `notes`                      | Notes on interpretation, scope, or limitations of the source.               |
| `literature_producer_flag`   | `TRUE` when the country is present in the literature-based producer list.   |

### Data dictionaries for producer input templates

#### `config/snp_producer_countries_literature.csv`

Manual input template for producer countries identified from literature or industry sources. It should be curated manually; the pipeline does not infer literature evidence automatically.

| Variable                | Description                                                                                                |
| ----------------------- | ---------------------------------------------------------------------------------------------------------- |
| `reporter_iso`          | ISO alpha-3 code matching Comtrade reporter codes, e.g. `USA`, `CHN`, `SWE`.                               |
| `producer_country_name` | Country name as used in the literature source.                                                             |
| `product_scope`         | Product category covered by the source, e.g. `SNP`, `nicotine pouches`, `heated tobacco`, `HS 2404 broad`. |
| `source_short`          | Short source label or citation key.                                                                        |
| `source_url`            | URL, DOI, report link, or other persistent source identifier.                                              |
| `notes`                 | Free-text notes on evidence strength, time coverage, company scope, or limitations.                        |

#### `config/snp_production_data.csv`

Manual input template for production values where credible production data are available. If this file is populated, `180_flow_sensitivity.r` computes production-augmented apparent consumption.

| Variable                         | Description                                                                                                                                                    |
| -------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `reporter_iso`                   | ISO alpha-3 code of the producing country/economy.                                                                                                             |
| `year`                           | Production year.                                                                                                                                               |
| `proxy`                          | Product proxy to which the production estimate applies, e.g. `240412`, `core`, or `broad`.                                                                     |
| `production_value_usd`           | Domestic production value in current USD.                                                                                                                      |
| `production_value_usd_real_2022` | Domestic production value in constant 2022 USD. May be left blank if `production_value_usd` is supplied; the script will deflate it using the US CPI deflator. |
| `source_short`                   | Short source label or citation key.                                                                                                                            |
| `source_url`                     | URL, DOI, report link, or other persistent source identifier.                                                                                                  |
| `notes`                          | Free-text notes on method, coverage, product scope, or uncertainty.                                                                                            |
