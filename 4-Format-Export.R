# Description:
#   Stages 4 + 5. Places the uncertainty label (Diagnostic: in Model; Compass:
#   on Scenario), adds Region, applies the scenario prefix, pivots wide,
#   validates, and exports.
#
#   Inputs:  Data-Output/3-IAMC_Data-<set>.RDS
#            Data-Config/ScenarioInput.csv  (subScenario -> model)
#            (<set> via File_Suffix from Variable_Set in 0-Main.R)
#   Outputs: Data-Output/Data-Output-<set>.csv and Data-Output/Data-Output-<set>.xlsx
#            Columns: Model | Scenario | Region | Variable | Unit | <years>

# The component packages, not the tidyverse meta-package: tidyverse also requires
# dbplyr and ragg, and ragg needs system font libraries (fontconfig, harfbuzz)
# that a cluster module does not provide, so it cannot be installed there.
library(dplyr)
library(tidyr)
library(readr)
library(stringr)
library(writexl)
options(scipen = 999)


## * Preamble #################################################################

## ** Paths

if (!exists("Path_Config")) Path_Config <- "Data-Config"
if (!exists("File_Suffix")) File_Suffix <- "-Diagnostic"
if (!exists("Variable_Set")) Variable_Set <- sub("^-", "", File_Suffix)
Path_Output <- "Data-Output"
IAMC_Data   <- readRDS(file.path(Path_Output, paste0("3-IAMC_Data", File_Suffix, ".RDS")))

cat("Loaded IAMC_Data:", nrow(IAMC_Data), "rows\n\n")


## ** Constants

# Defaults apply only when not already set (e.g. by 0-Main.R).
if (!exists("Region_Name")) Region_Name <- "World"

# Prepended to every output Scenario name ("" = none). 0-Main.R sets it for the
# Compass set only, where the paper prefix is required.
if (!exists("Scenario_Prefix")) Scenario_Prefix <- ""

if (Variable_Set == "Compass" && !nzchar(trimws(Scenario_Prefix)))
  stop("Scenario_Prefix is blank: every Compass Scenario name needs the paper prefix.")

# Model name and the runs to report both come from ScenarioInput.csv: each
# sub-scenario label (percentile) is a Run, carrying the Model name to stamp
# (the model column, shared by both variable sets).
Scenario_Input <- read_csv(file.path(Path_Config, "ScenarioInput.csv"),
                           show_col_types = FALSE)
if (!"model" %in% colnames(Scenario_Input))
  stop("ScenarioInput.csv has no model column")
Run_Model <- distinct(Scenario_Input, Run = subScenario, Model = model)

# The Diagnostic set keeps the uncertainty in the Model name. The Compass set
# has a single Model version, so the trailing "[...]" label moves from Model to
# the Scenario name: "FRIDA 3.1 [02.5 Percentile]" -> Model "FRIDA 3.1",
# Scenario "<prefix>C400-lin [02.5 Percentile]".
if (Variable_Set == "Compass") {
  Run_Model <- Run_Model |>
    mutate(Scenario_Label = str_extract(Model, "\\s*\\[[^]]*\\]$"),
           Model          = str_trim(str_remove(Model, "\\s*\\[[^]]*\\]$")))
  if (any(is.na(Run_Model$Scenario_Label)))
    stop("Every Compass model needs a trailing [...] uncertainty label in ScenarioInput.csv")
  if (n_distinct(Run_Model$Model) != 1)
    stop("Compass reports one Model version; ScenarioInput.csv models differ: ",
         paste(unique(Run_Model$Model), collapse = ", "))
} else {
  Run_Model <- mutate(Run_Model, Scenario_Label = "")
}

# Run values to include in the output. Default: every sub-scenario in the file.
if (!exists("Reported_Runs")) Reported_Runs <- Scenario_Input$subScenario

# Year range for output. NA = use full range in the data.
if (!exists("Year_Start")) Year_Start <- NA
if (!exists("Year_End"))   Year_End   <- NA


## * Stage 4: Format ##########################################################

Horizon_Start <- if (is.na(Year_Start)) min(IAMC_Data$Year) else Year_Start
Horizon_End   <- if (is.na(Year_End))   max(IAMC_Data$Year) else Year_End

cat("Year horizon:", Horizon_Start, "—", Horizon_End, "\n\n")

IAMC_Wide <- IAMC_Data |>

  filter(Run %in% Reported_Runs,
         Year >= Horizon_Start,
         Year <= Horizon_End) |>

  left_join(Run_Model, by = "Run") |>       # Model name + label per sub-scenario

  mutate(
    Region   = Region_Name,
    # The prefix and Scenario_Label are both "" outside Compass.
    Scenario = paste0(Scenario_Prefix, Scenario, Scenario_Label)
  ) |>

  pivot_wider(
    id_cols     = c(Model, Scenario, Region, Variable, Unit),
    names_from  = Year,
    values_from = Value
  ) |>

  arrange(Scenario, Variable)

cat("IAMC_Wide:", nrow(IAMC_Wide), "rows x", ncol(IAMC_Wide), "columns\n")
cat("Scenarios:", paste(sort(unique(IAMC_Wide$Scenario)), collapse = ", "), "\n")
cat("Variables:", paste(sort(unique(IAMC_Wide$Variable)), collapse = ", "), "\n\n")


## ** Validation checks -------------------------------------------------------

Year_Column_Names <- setdiff(colnames(IAMC_Wide), c("Model", "Scenario", "Region", "Variable", "Unit"))
All_Scenarios     <- sort(unique(IAMC_Wide$Scenario))

if ("2060" %in% Year_Column_Names) {
  cat("CHECK PASS: year 2060 present\n")
} else {
  cat("CHECK FAIL: year 2060 missing\n")
}

Incomplete_Coverage <- IAMC_Wide |>
  count(Variable, name = "N_Scenarios") |>
  filter(N_Scenarios < length(All_Scenarios))

if (nrow(Incomplete_Coverage) == 0) {
  cat("CHECK PASS: all IAMC variables present in all", length(All_Scenarios), "scenarios\n")
} else {
  cat("CHECK WARN: variable(s) missing in one or more scenarios:\n")
  print(Incomplete_Coverage)
}

NA_Value_Count <- sum(is.na(select(IAMC_Wide, all_of(Year_Column_Names))))
if (NA_Value_Count == 0) {
  cat("CHECK PASS: no NA values in year columns\n")
} else {
  cat("CHECK WARN:", NA_Value_Count, "NA(s) in year columns\n")
}

## head(IAMC_Wide[, 1:10])
## filter(IAMC_Wide, Variable == "Emissions|CO2")


## * Stage 5: Export ##########################################################

# Same table written two ways: CSV (blanks for missing) and XLSX.
Output_Csv  <- file.path(Path_Output, paste0("Data-Output", File_Suffix, ".csv"))
Output_Xlsx <- file.path(Path_Output, paste0("Data-Output", File_Suffix, ".xlsx"))

write.csv(IAMC_Wide, Output_Csv, na = "", row.names = FALSE)
write_xlsx(IAMC_Wide, Output_Xlsx)

cat("\nSaved:", Output_Csv, "\n")
cat("Saved:", Output_Xlsx, "\n")
cat("Final output:", nrow(IAMC_Wide), "rows,", ncol(IAMC_Wide), "columns\n")
cat("Year columns:", length(Year_Column_Names), "(", min(Year_Column_Names), "-", max(Year_Column_Names), ")\n")