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

For country `c` and year `t`, the basic market proxy was defined as:

$$
market\_proxy_{ct}=import\_value\_usd_{ct}
$$

Market dynamics were measured using both logarithmic annual growth and indexed growth relative to the 2022 baseline:

$$
growth_{ct}=\log(1+market\_proxy_{ct})-\log(1+market\_proxy_{c,t-1})
$$

$$
index_{ct}=100\times\frac{market\_proxy_{ct}}{market\_proxy_{c,2022}}
$$

To facilitate cross-country comparisons, additional normalization measures were calculated:

$$
per\_capita_{ct}=\frac{market\_proxy_{ct}}{population_{ct}}
$$

$$
share\_tobacco_{ct}=\frac{import\_value\_2404_{ct}}{import\_value\_2402_{ct}+import\_value\_2403_{ct}+import\_value\_2404_{ct}}
$$

The main outcome indicators included:

* import values for all products in heading 2404, listed separately;
* import value for the broader HS 2404 basket;
* year-on-year growth in imports;
* indexed growth relative to 2022;
* per-capita import value; and
* the share of HS 2404 products within the broader nicotine-product market.

### Treatment of quantities and unit values

Trade value in current US dollars was treated as the primary analytical measure. Reported quantities and net weights were used only as supplementary validation indicators because countries may report HS 2404 products using heterogeneous quantity units. In addition, changes in product mix may substantially alter unit prices without corresponding changes in physical consumption volumes.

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

For countries lacking reporter-side import statistics, an alternative mirror estimate was constructed using partner-reported exports to the target country:

$$
mirror\_import_{ct}=\sum exports\_to_c
$$

Mirror statistics were maintained as a separate analytical series and were not automatically merged with reporter-declared import data.

### Data processing pipeline

The analytical pipeline consisted of the following stages:

1. Retrieval of availability metadata for country–year–flow combinations under HS 2022;
2. Extraction of annual UN Comtrade data for 2022–2025 covering imports, exports, re-imports, and re-exports for the selected HS 2404 subheadings;
3. Construction of a raw country–year–flow–HS-code table without prior aggregation;
4. Detection and flagging of anomalies, including missing values, zero-value records with positive quantities, abrupt unit-value changes, and quantity-unit inconsistencies;
5. Aggregation into the narrow, core, and broad proxy definitions;
6. Computation of logarithmic growth indicators and 2022-based indices;
7. Separate reporting of complete and partial 2025 observations; and
8. Benchmarking against HS 2402 and HS 2403 to evaluate whether growth in HS 2404 reflected structural substitution away from traditional tobacco products.

### Derived analytical dataset

The final analytical dataset consisted of a longitudinal country-year-flow-proxy panel including:

* trade values in current USD;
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

#### Dynamics
Input proxy rows: 4182 
Dynamics rows: 4182 
Import dynamics rows: 2342 
Output: data/derived/comtrade_hs2404_dynamics_long.csv 