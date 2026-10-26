# Description:
#   Main control script. Defines every parameter that may change between runs
#   and sources the four pipeline stages in order. Edit the Parameters section,
#   then source this file to run the full pipeline.
#
#   The stage scripts define the same parameters with `if (!exists(...))`
#   fallbacks, so each can still be run standalone (fresh R session) for
#   line-by-line inspection. Note: parameters persist in the session after a
#   run — restart R or rm() them before relying on a stage script's defaults.
#
#   Inputs:  parameters below
#   Outputs: Data-Output/Data-Output.csv (plus stage intermediates)

## * Parameters ###############################################################

## ** Variable set

# Which submission's variable set to process. Selects the mapping CSV and the
# calculate script; stages 1/3/4 are generic and read Path_Mapping/File_Suffix.
#   "Diagnostic" = IAM community diagnostic assessment protocol (core variables)
#   "Compass"    = Scenario Compass variable set
# Edit the default below when sourcing this file directly (RStudio); run-pipeline.sh
# overrides it through the FRIDA_VARIABLE_SET environment variable.
Variable_Set <- Sys.getenv("FRIDA_VARIABLE_SET", unset = "Compass")

if (!Variable_Set %in% c("Diagnostic", "Compass"))
  stop("Variable_Set must be \"Diagnostic\" or \"Compass\", not \"", Variable_Set, "\"")

Path_Mapping <- file.path("Mapping", paste0("Variable-Mapping-", Variable_Set, ".csv"))
File_Suffix  <- paste0("-", Variable_Set)   # e.g. Data-Output/1-All_Data-Diagnostic.RDS

## ** Input data (1-Ingest.R)

# "Data-Input" = real FRIDA output (git-ignored); "Data-Config" holds the small
# tracked config files (FolderScenarioMap.csv, ScenarioInput.csv).
Path_Input  <- "Data-Input"
Path_Config <- "Data-Config"

# The run ids to ingest, their sub-scenario labels (percentiles), and the Model
# name are all listed in <Path_Config>/ScenarioInput.csv
# (columns: id | subScenario | model). Each run id becomes one Run, keyed by
# its label. The model column's trailing "[...]" label carries the uncertainty:
# Diagnostic keeps it in the Model name; Compass (one Model version) moves it
# onto the Scenario name.

# Ingest a single scenario from FolderScenarioMap.csv instead of every mapped
# one, and report it under a different name. Only_Scenario matches the map's
# `scenario` column; Rename_Scenario reaches only the Scenario column in the
# output, so the input files are still read under the mapped name (csvFiles
# reads Data-Input/<Only_Scenario>.csv). NA = every scenario, mapped name kept.
# Set by run-pipeline.sh --emb.
Only_Scenario   <- Sys.getenv("FRIDA_ONLY_SCENARIO")
Rename_Scenario <- Sys.getenv("FRIDA_SCENARIO_NAME")
if (!nzchar(Only_Scenario))   Only_Scenario   <- NA_character_
if (!nzchar(Rename_Scenario)) Rename_Scenario <- NA_character_

## ** Calculation (2-Calculate.R)

# Reference scenario for baseline-relative variables (Policy Cost|Consumption
# Loss, Policy Cost|Additional Total Energy System Cost). Must match a scenario
# name in Data-Input/FolderScenarioMap.csv (the Current-Policies / current-policy baseline).
Baseline_Scenario <- "Current-Policies"

## ** Output format (4-Format-Export.R)

Region_Name <- "World"

# Paper prefix prepended verbatim to every Scenario name in the Compass output
# (e.g. "An Overview of FRIDA v3.1..."), so include any separator you want
# before the scenario name. Required for Compass — a blank prefix stops the run.
# The Diagnostic output keeps the plain scenario names. run-pipeline.sh passes
# it through FRIDA_SCENARIO_PREFIX (--prefix, or prompted); when sourcing this
# file directly, set the unset value below.
Compass_Scenario_Prefix <- Sys.getenv("FRIDA_SCENARIO_PREFIX", unset = "")

if (Variable_Set == "Compass" && !nzchar(trimws(Compass_Scenario_Prefix)))
  stop("Compass_Scenario_Prefix is blank: every Compass Scenario name needs the ",
       "paper prefix. Pass --prefix to run-pipeline.sh or set it in 0-Main.R.")

Scenario_Prefix <- if (Variable_Set == "Compass") Compass_Scenario_Prefix else ""

# Runs (sub-scenarios) to report. NA/unset = every sub-scenario in
# ScenarioInput.csv. Set to a subset of the labels (e.g. c("p50")) to restrict.
# Reported_Runs <- c("p0", "p50", "p100")

# Report only the unlabelled headline run (blank subScenario, e.g. defaultRun,
# the Best Estimate), dropping the percentile models. Set by
# run-pipeline.sh --no-subscenarios; equivalent to Reported_Runs <- c(NA, "").
if (Sys.getenv("FRIDA_NO_SUBSCENARIOS") == "1")
  Reported_Runs <- c(NA_character_, "")

# Year range for the output file. NA = full range present in the data.
Year_Start <- NA
Year_End   <- NA


## * Run Pipeline #############################################################

source("1-Ingest.R")
source(paste0("2-Calculate-", Variable_Set, ".R"))
source("3-Map.R")
source("4-Format-Export.R")
