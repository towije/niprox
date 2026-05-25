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

For country `c`, year `t` and market `M` the basic market proxy was defined as:

$$
M_{ct}^{\mathrm{proxy}} = I_{ct}^{\mathrm{USD}}
$$

Market dynamics were measured using both logarithmic annual growth `G` and indexed growth relative to the 2022 baseline:

$$
G_{ct}=\log(1+M_{ct}^\mathrm{proxy})-
\log(1+M_{c,t-1}^\mathrm{proxy})
$$

$$
index_{ct}=100\times\frac{M_{ct}^\mathrm{proxy}}
{M_{c,2022}^\mathrm{proxy}}
$$

To facilitate cross-country comparisons, additional normalization measures were calculated, per capita `PC` and share tobacco `ST`:

$$
PC_{ct}=\frac{M_{ct}^\mathrm{proxy}}{population_{ct}}
$$

$$
ST_{ct}=\frac{
  I_{ct}^{2404}}
  {I_{ct}^{2402}
  +I_{ct}^{2403}
  +I_{ct}^{2404}}
$$

The main outcome indicators included:

* import values for all products in heading 2404, listed separately;
* import value for the broader HS 2404 basket;
* year-on-year growth in imports;
* indexed growth relative to 2022;
* per-capita import value; and
* the share of HS 2404 products within the broader nicotine-product market.

### Treatment of quantities and unit values

Trade value in current US dollars was retained as the nominal analytical measure. A parallel real-value measure was added by deflating current USD values with the annual average US CPI (`CPIAUCSL`) and expressing values in constant 2022 USD:

$$
value\_usd\_real\_2022 = \frac{value\_usd}{US\_CPI_t / US\_CPI_{2022}}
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
I_{ct}^\mathrm{mirror}=\sum E_c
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
8. Separate reporting of complete and partial 2025 observations; and
9. Benchmarking against HS 2402 and HS 2403 to evaluate whether growth in HS 2404 reflected structural substitution away from traditional tobacco products.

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

These measures enabled both cross-sectional and longitudinal analyses of the emerging global market for modern nicotine products.

### Precessing

#### Raw table
Input rows: 28618 
Raw table rows: 2788 
Unique key: TRUE 
Output: data/derived/comtrade_hs2404_raw_table.csv 

#### Cleaning

Input rows: 2788 
Flagged rows: 2788 
Rows with any anomaly: 1154 
Rows with critical anomaly: 0 
Clean rows for value proxy: 2788 
Output: data/derived/comtrade_hs2404_flagged.csv 

#### Proxy

Input rows: 2788 
Proxy rows: 4182 
Output: data/derived/comtrade_hs2404_proxies_long.csv 

#### Deflation

Input proxy rows: 4182 
Deflated proxy rows: 4182 
Base year: 2022 
Output: data/derived/comtrade_hs2404_proxies_long_deflated.csv 

#### Dynamics
Input proxy rows: 4182 
Dynamics rows: 4182 
Import dynamics rows: 2342 
Output: data/derived/comtrade_hs2404_dynamics_long.csv 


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

