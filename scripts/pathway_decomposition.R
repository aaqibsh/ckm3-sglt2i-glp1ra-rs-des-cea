#!/usr/bin/env Rscript
# =============================================================================
# Pathway decomposition of the base-case increments (Shapley values; no model run)
# =============================================================================
# Usage:  Rscript scripts/pathway_decomposition.R
# Reads <OUT_DIR>/tables/scenarios_stage3_pathways*_incremental.csv (the 16 runs
# of analysis/run_scenarios.R 3 pathways: every on/off combination of the
# treatment-effect pathways MACE, HF hospitalization, CV death and kidney slope,
# switched off in both classes at once) and, when the patient numbers match, checks
# the all-on run against base_case_stage3_incremental.csv. Each increment v(S)
# (cost, QALYs, INMB) with the
# pathways in S on is split exactly:
#   v(all) = v(none) + sum over pathways k of phi_k,
#   phi_k  = sum over S not holding k of |S|! (n - |S| - 1)! / n! [v(S + k) - v(S)]
# v(none) is the drug cost with no treatment effect. Writes
# <OUT_DIR>/tables/pathways_stage3.csv.
# =============================================================================

suppressPackageStartupMessages(library(data.table))
OUT_DIR <- Sys.getenv("CKM_OUT", if (Sys.getenv("CKM_ANALYSIS", "hr") == "hr") "outputs" else "outputs_matched")
tab <- function(x) file.path(OUT_DIR, "tables", x)
WTP <- 120000
PATHWAYS <- c("MACE", "HF hospitalization", "CV death", "Kidney")

files <- list.files(file.path(OUT_DIR, "tables"), pattern = "^scenarios_stage3_pathways.*_incremental[.]csv$", full.names = TRUE)
runs <- rbindlist(lapply(files, fread))[, .(scenario, comparison, inc_cost, inc_qaly)]
runs[, inmb := WTP * inc_qaly - inc_cost]
runs[, key := sub("^Pathways on: ", "", scenario)]
set_key <- function(on) if (length(on)) paste(PATHWAYS[PATHWAYS %in% on], collapse = ", ") else "none"
all_sets <- unlist(lapply(0:4, function(k) combn(PATHWAYS, k, simplify = FALSE)), recursive = FALSE)
missing <- setdiff(vapply(all_sets, set_key, ""), unique(runs$key))
if (length(missing)) stop("Pathway runs missing: ", paste(missing, collapse = " | "))

base <- fread(tab("base_case_stage3_incremental.csv"))
all_on <- runs[key == set_key(PATHWAYS)][base, on = "comparison"]
cat(sprintf("All-on run vs base case: max cost difference %.6g, max QALY difference %.6g (identical when both use the same patients)\n",
            max(abs(all_on$inc_cost - all_on$i.inc_cost)), max(abs(all_on$inc_qaly - all_on$i.inc_qaly))))

n <- length(PATHWAYS)
out <- rbindlist(lapply(unique(runs$comparison), function(cmp) {
  r <- runs[comparison == cmp]
  v <- function(on, col) r[key == set_key(on)][[col]]
  rbindlist(lapply(c("inc_cost", "inc_qaly", "inmb"), function(col) {
    phi <- vapply(PATHWAYS, function(k) {
      others <- setdiff(PATHWAYS, k)
      subsets <- unlist(lapply(0:(n - 1), function(m) combn(others, m, simplify = FALSE)), recursive = FALSE)
      sum(vapply(subsets, function(S) {
        w <- factorial(length(S)) * factorial(n - length(S) - 1) / factorial(n)
        w * (v(c(S, k), col) - v(S, col))
      }, numeric(1)))
    }, numeric(1))
    none <- v(character(0), col); total <- v(PATHWAYS, col)
    stopifnot(abs(none + sum(phi) - total) < 1e-6 * max(1, abs(total)))
    data.table(comparison = cmp, measure = col,
               component = c("Drug cost, no treatment effect", PATHWAYS, "Total (all pathways)"),
               value = c(none, phi, total))
  }))
}))
out <- dcast(out, comparison + component ~ measure, value.var = "value")
out[, component := factor(component, levels = c("Drug cost, no treatment effect", PATHWAYS, "Total (all pathways)"))]
setorder(out, comparison, component)
setcolorder(out, c("comparison", "component", "inc_cost", "inc_qaly", "inmb"))
fwrite(out, tab("pathways_stage3.csv"))
print(out[, .(comparison, component, inc_cost = round(inc_cost), inc_qaly = round(inc_qaly, 4), inmb = round(inmb))])
