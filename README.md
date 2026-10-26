# FRIDA IAMC Post Processing

R code to process output files from FRIDA model to refactor and format in IAMC
format. One pipeline serves two submissions, selected by `Variable_Set` in
0-Main.R:

- **Diagnostic** — the IAM community diagnostic assessment protocol
- **Compass** — the Scenario Compass variable names and units follow the IAMC common-definitions
  repository

Each set has its own mapping CSV (`Mapping/Variable-Mapping-<set>.csv`) and
calculate script (`2-Calculate-<set>.R`, sharing `2-Constants.R`); stages
1/3/4 are generic. Intermediates and outputs are suffixed with the set name,
so both sets can be ingested side by side.

Additional sets can be added by replicating the existing structure used for
these two sets of calculations.

## Resources

**Diagnostic set**

IAM community diagnostic assessment protocol
https://zenodo.org/records/19554965

Protocol variable list
https://docs.google.com/spreadsheets/d/1WB_QZ2r5vusTELJ-DnpAbMNpIvoQk-cK85VCdgOuv_Y/edit?gid=211150776#gid=211150776

**Compass set**

Scenario Compass initiative
https://scenariocompass.org/

IAMC common-definitions (source of the Compass variable names and units)
https://github.com/IAMconsortium/common-definitions

## Instructions

1. Place each FRIDA uncertainty-analysis output folder in Data-Input. Each
   folder holds the per-variable parameter-space files under
   `<folder>/detectedParmSpace/PerVarFiles-RDS/<frida_variable>.RDS`.
2. List every input folder and its short, official scenario name in
   `Data-Config/FolderScenarioMap.csv`.
3. List the runs to report in `Data-Config/ScenarioInput.csv`. Each row's `id`
   is a parameter-space run id, a statistic name
   (`mean`/`median`/`defaultRun`/`Quantile*`), or `csvFiles` (read from
   `Data-Input/<scenario>.csv`), paired with a sub-scenario label and the Model
   name. See the ScenarioInput.csv section below for all options.
4. Set the run parameters in 0-Main.R (baseline scenario, region, year range).
5. Run the pipeline, either way:
   - `./run-pipeline.sh` — asks which variable set to build, prints the run plan
     for confirmation, and runs stages 1-4. Takes the answer as an argument too:
     `./run-pipeline.sh compass`, `diagnostic`, or `both`. A Compass run also
     asks for the paper prefix, or takes it with `--prefix "..."`.
   - Source 0-Main.R in RStudio, using the `Variable_Set` default set in that
     file (for Compass, set the `Compass_Scenario_Prefix` default too). Rerun with the other set for the other submission — outputs do not
     overwrite each other.

### The run plan

Before running anything, `run-pipeline.sh` prints how the output will be
produced and waits for confirmation:

- every scenario in `FolderScenarioMap.csv`, the folder behind it, and whether
  the sources its ids need are on disk (`ready`, or `SKIPPED` with the reason:
  `no run folder`, `no PerVarFiles-RDS`, `no plotData`, `no <scenario>.csv`)
- which scenario is the `Baseline_Scenario` — or a warning that the baseline
  matches nothing in the run, which would empty the Policy Cost variables
- the output Model and Scenario name for each set (Compass adds the paper
  prefix and the uncertainty label), and every row of `ScenarioInput.csv`
- the output files, the scenario x series count, Region and year range

`-y` / `--yes` skips the prompt. A batch job with no terminal prints the plan
and proceeds without asking.

**`--prefix "TEXT"`** sets the paper prefix prepended verbatim to every Compass
Scenario name (e.g. `--prefix "An Overview of FRIDA v3.1..."`; include any
separator you want before the scenario name). It is required for Compass: when
omitted the script prompts for it, and a batch job with no terminal stops with
an error. It is passed to 0-Main.R as `FRIDA_SCENARIO_PREFIX`.

**`--no-subscenarios`** reports only the rows with a blank `subScenario` (the
Best Estimate), dropping the percentile models. It sets `Reported_Runs <- c(NA, "")` in
0-Main.R via `FRIDA_NO_SUBSCENARIOS`; the equivalent when sourcing 0-Main.R
directly is to set `Reported_Runs` yourself. The run stops with an explanation
if no unlabelled row exists to report.

## Inputs

### Data-Config/FolderScenarioMap.csv

Maps each input folder (the full FRIDA output folder name) to the short scenario
name used in the output. Folders not listed here are ignored; the scenario name
is whatever short label you choose. One of these names is the reference scenario
set by `Baseline_Scenario` in 0-Main.R.

| folder | scenario |
|---|---|
| \<full FRIDA output folder name> | ScenarioA |
| \<full FRIDA output folder name> | ScenarioB |

### Data-Config/ScenarioInput.csv

One row per reported run. Each row picks a data series with `id`, labels it with
`subScenario`, and stamps a Model name with `model` (shared by the IAMC
Diagnostic and Scenario Compass sets). Run ids and statistic ids
can be mixed in the same file.

**`id`** — which series to read, one of two kinds:

- **A run id** (a number, e.g. `37996`) — reads that single parameter-space run
  from the per-variable files under
  `<folder>/detectedParmSpace/PerVarFiles-RDS/`.
- **A statistic name** — reads a precomputed statistic from the fit-uncertainty
  plotData CSVs under
  `<folder>/figures/CI-plots/completeEquallyWeighted/plotData/` instead. Allowed
  values:
  - `mean` — mean across the parameter space
  - `median` — the 50th percentile (alias for `Quantile0.5`)
  - `defaultRun` — the model's default (calibrated) run
  - `Quantile<q>` — any quantile column present in the plotData files, where
    `<q>` is the fraction: `Quantile0.025`, `Quantile0.165`, `Quantile0.5`,
    `Quantile0.835`, `Quantile0.975`
- **`csvFiles`** — reads a single-run trajectory straight from the top-level
  `Data-Input/<scenario>.csv` (a `Year` column plus one column per FRIDA
  variable, native names with `[1]` subscripts), keyed by the scenario name
  rather than the scenario folder. Unlike the other ids it does not look inside
  the scenario folder at all.

**`subScenario`** — the label that keys the run internally; each row needs a
distinct one. It never reaches the output: the uncertainty is carried by the
`model` label below. Leave it **blank** for the headline run
(`defaultRun`, the Best Estimate), which `--no-subscenarios` keeps on its own.

**`model`** — the Model version plus a trailing `[...]` uncertainty label.
The Diagnostic set stamps it as the Model name unchanged. The Compass set has
a single Model version, so it splits it: Model `FRIDA 3.1`, and the `[...]`
label is appended to the Scenario name. Every Compass row therefore needs the
label, and all rows must share the same version.

| id | subScenario | model |
|---|---|---|
| defaultRun | | FRIDA 3.1 [Best Estimate] |
| Quantile0.025 | percentile2.5 | FRIDA 3.1 [02.5 Percentile] |
| Quantile0.975 | percentile97.5 | FRIDA 3.1 [97.5 Percentile] |
| \<run id> | STAp50 | Model Name |

Statistic ids require the plotData CSVs; run ids require the per-variable RDS
files; `csvFiles` requires the top-level `Data-Input/<scenario>.csv`. If a
variable is missing the requested statistic column, or a source a row needs is
not present, that piece is skipped with a note.

## Output Format

The output format adheres to IAMC timeseries data format guidelines. The
Scenario name is the scenario label from FolderScenarioMap.csv. Where the
uncertainty goes depends on the variable set:

- **Diagnostic** — Model is the full `model` value from ScenarioInput.csv,
  uncertainty label included; the Scenario name is unchanged.
- **Compass** — Model is the version alone (`FRIDA 3.1`); the Scenario name is
  `Compass_Scenario_Prefix` (0-Main.R, the paper prefix) + scenario label +
  the uncertainty label, e.g. `<prefix>ScenarioA [02.5 Percentile]`.

Diagnostic:

| Model | Scenario | Region | Variable | Unit | YYYY1 | YYYY2 | YYYY... |
|---|---|---|---|---|---|---|---|
| FRIDA 3.1 [Best Estimate] | ScenarioA | World | Variable Name | Units | xx.x | xxx.x | ... |
| FRIDA 3.1 [97.5 Percentile] | ScenarioA | World | Variable Name | Units | xx.x | xxx.x | ... |

Compass:

| Model | Scenario | Region | Variable | Unit | YYYY1 | YYYY2 | YYYY... |
|---|---|---|---|---|---|---|---|
| FRIDA 3.1 | \<prefix>ScenarioA [Best Estimate] | World | Variable Name | Units | xx.x | xxx.x | ... |
| FRIDA 3.1 | \<prefix>ScenarioA [97.5 Percentile] | World | Variable Name | Units | xx.x | xxx.x | ... |

## Process

### 0. Main

0-Main.R holds every parameter that changes between runs and sources the four
stages in order: 

- Variable_Set — "Diagnostic" or "Compass"; selects the mapping CSV
  (Path_Mapping), the calculate script, and the file suffix (File_Suffix) used
  on all intermediates and outputs. Reads the `FRIDA_VARIABLE_SET` environment
  variable when set (that is how run-pipeline.sh passes the choice), otherwise
  uses the default written in 0-Main.R
- Path_Input — Data-Input holds the FRIDA output folders
- Baseline_Scenario — reference scenario for loss-vs-baseline variables (default Current-Policies)
- Region_Name — output Region column
- Compass_Scenario_Prefix — paper prefix prepended verbatim to every Compass
  Scenario name (e.g. "An Overview of FRIDA v3.1..."). Required: a Compass run
  stops if it is blank. Read from `FRIDA_SCENARIO_PREFIX`, which run-pipeline.sh
  sets from `--prefix` or by prompting for it
- Reported_Runs — subset of the ScenarioInput.csv sub-scenarios to report; unset = all.
  Set to `c(NA, "")` — which `FRIDA_NO_SUBSCENARIOS=1` does, from
  run-pipeline.sh --no-subscenarios — to keep only the unlabelled headline run
- Year_Start, Year_End — output year range; NA = full range in the data

The parameter sets to read and the Model name come from
Data-Config/ScenarioInput.csv rather than 0-Main.R. The stage scripts keep the
same parameters as defaults behind if (!exists(...)), so each can still be run
standalone in a fresh R session (defaulting to the Diagnostic set).


### 1. Ingest

- For each folder in FolderScenarioMap.csv, loads the series named in
  ScenarioInput.csv and stacks them into All_Data. Run ids come from the
  per-variable files under `<folder>/detectedParmSpace/PerVarFiles-RDS/`;
  statistic ids (mean/median/defaultRun/Quantile*) come from the fit-uncertainty
  plotData CSVs under `<folder>/figures/CI-plots/completeEquallyWeighted/plotData/`;
  `csvFiles` reads the wide single-run table `Data-Input/<scenario>.csv` directly
  (keyed by scenario name, not folder).
- Only the FRIDA variables named in the selected
  Mapping/Variable-Mapping-\<set>.csv are read, so the large files that never
  reach the output are never loaded off disk. Folders still downloading (a
  needed source not present yet, or missing variables) are skipped with a note.
- Each id's `subScenario` label becomes the Run. One row per FRIDA variable, run, year, and scenario.
- Saves to Data-Output/1-All_Data-\<set>.RDS.

| Scenario | Variable | Run | Year | Value |
|---|---|---|---|---|
| ScenarioA | frida_variable | | YYYY | xx.xxx |
| ScenarioA | frida_variable | STAquantile50 | YYYY | xxx.xx |

### 2. Calculate

- One script per variable set: 2-Calculate-Diagnostic.R or
  2-Calculate-Compass.R (0-Main.R sources the one matching Variable_Set).
  Conversion constants shared by both live in 2-Constants.R; set-specific
  constants stay in the owning script's Preamble.
- Derives composite IAMC variables and applies unit conversions.
- Each IAMC variable that requires processing has its own section. Calculations
  are appended to All_Data under calc_ names.
- Saves to Data-Output/2-All_Data_Calc-\<set>.RDS.

### 3. Map

- Joins All_Data with the selected Mapping/Variable-Mapping-\<set>.csv to
  replace FRIDA variable keys with IAMC variable names and units.
- Add a row to the set's mapping CSV for each new variable.
- Unmapped variables are dropped. The last three columns document the FRIDA
  source, its units, and the transformation applied. One FRIDA/calc key may
  feed several IAMC variables (e.g. Compass Consumption also maps to
  Expenditure|Households).
- Saves to Data-Output/3-IAMC_Data-\<set>.RDS.

| IAMC Variable | IAMC Unit | IAMC Description | Variable | FRIDA Variable | FRIDA Unit | Transformation |
|---|---|---|---|---|---|---|
| IAMC Variable Name | unit | Description | frida_variable | Module.Variable name | unit | operation and constant |

## 4. Format and Export

- Filters to Reported_Runs and the Year_Start–Year_End horizon.
- Stamps the Model name from ScenarioInput.csv, adds the Region, and pivots
  to the wide IAMC layout. For Compass, the `[...]` uncertainty label moves
  from the Model name to the end of the Scenario name, and the paper prefix
  goes in front.
- Writes Data-Output/Data-Output-\<set>.csv and .xlsx (requires the writexl
  package).

