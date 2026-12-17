# AGENTS.md — CKM-HEOR model

Guide for coding agents working in this repository. Version v1.1.0 (December 2026). The model is
described in `docs/MODEL_SPECIFICATION.md`; every input with its source is in
`docs/PARAMETER_SOURCES.md` (generated); design decisions and their rationale are in
`docs/DECISION_LOG.md` (D-001 to D-049, index at the top).

## The model

Patient-level discrete event simulation in R (WARDEN 2.0.6) of the cost-effectiveness of SGLT2
inhibitors vs GLP-1 receptor agonists vs standard of care (SoC) in US adults with
cardiovascular-kidney-metabolic (CKM) syndrome.

| Design | Choice |
|:--|:--|
| Comparison | Class-level SGLT2i + SoC vs GLP-1 RA + SoC vs SoC; 8 agents (16 SGLT2i vs incretin pairs) as an exploratory analysis |
| Population | CKM stage 3 (production runs); stages 2 and 4a exist in the code |
| Outcomes | MI, stroke, HF hospitalization, CKD progression to kidney failure, cardiovascular and other death |
| Risk equations | PREVENT 10-year equations (full model with UACR and HbA1c), checked against `preventr` |
| Kidney | Continuous eGFR trajectory calibrated to the KFRE and trial placebo slopes; treatment as an eGFR slope ratio |
| Perspective, horizon | US health care sector; lifetime (10 and 20 years as scenarios) |
| Discounting, threshold | 3% for costs and outcomes; $120,000 per QALY |
| Co-primary analyses | Kidney effects derived from hazard ratios (`CKM_ANALYSIS=hr`, `outputs/`) and matched to trial eGFR slopes (`CKM_ANALYSIS=matched`, `outputs_matched/`) |

## Files

| Path | What it is |
|:--|:--|
| `R/00_setup.R` | Packages, run sizes (`CKM_MODE`), output folder (`OUT_DIR`) |
| `R/01_parameters.R` | All parameters (`build_param_lists()`), agent inputs (`DRUG_SPECIFIC_INPUTS`) |
| `R/02_population.R` | Simulated cohort by CKM stage |
| `R/03_risk_equations.R` | PREVENT equations and background mortality |
| `R/04_treatment.R` | Treatment effects, waning, hazard rescaling, eGFR trajectory helpers |
| `R/05_events.R`, `R/06_reactions.R` | WARDEN event list and event reactions |
| `R/07_costs_utilities.R` | Costs and utilities |
| `R/08_run_model.R` | Orchestrator (`run_ckm_model()`, calls `WARDEN::run_sim()`) |
| `R/09_results.R` | Pairwise results, full incremental analysis, DSA, CEAC |
| `R/10_validation.R`, `R/11_patient_outputs.R` | Validation checks; subgroups and patient-level outputs |
| `analysis/` | Run scripts: base case, scenarios, DSA, PSA, `combine_results.R`, `validate_minimal.R` |
| `scripts/` | Post-processing without simulation: price scenarios, pathway decomposition, kidney calibration and slope check, parameter table, tables and figures |
| `tests/test_helpers.R` | Unit checks of helper functions |
| `.github/`, `ci/` | GitHub Actions workflow, R setup, version check, two-process runner |

## How to run

Run sizes come from `CKM_MODE` (`pilot` default, `production`). Every script takes the CKM stage as
its first argument.

| Run | pilot | production |
|:--|:--|:--|
| Base case `run_base_case.R 3` (keeps patient-level output) | 500 patients | 20,000 patients |
| Scenarios `run_scenarios.R 3 structural\|agents\|r7\|pathways [part n_parts]` (29 structural in 16 parts, 4 agent runs, 16 pathway runs) | 200 patients | 20,000 patients |
| DSA `run_dsa.R 3 [shard 26]` (53 parameters) | 500 patients | 20,000 patients |
| PSA `run_psa.R 3 [chunk]` (10 chunks, seeds 101-149; resumable) | 10 × 2 simulations × 100 patients | 500 iterations × 1,000 patients |
| `analysis/combine_results.R`, `scripts/price_scenarios.R`, `scripts/pathway_decomposition.R` | post-processing | post-processing |

After every code change (about 20 seconds):

```bash
Rscript tests/test_helpers.R
Rscript analysis/validate_minimal.R
```

A full production analysis takes more than a day on one core. The workflow
`.github/workflows/ckm-run.yml` runs it in parallel on GitHub Actions: input `mode` (`pilot` first,
then `production`), `analysis` (`hr` or `matched`) and `task` (`full`; `dsa-shards` to rerun DSA shards
that hit the time limit; `targeted` for the base case, agent runs, the newest scenarios and the pathway
runs). Results are uploaded as the artifact `ckm-results-<mode>`. Fixed seeds and common random numbers
make every run reproducible.

## Rules for code changes

1. Source order: 00_setup → 01_parameters → 02_population → 03_risk_equations → 04_treatment →
   07_costs_utilities → 05_events → 06_reactions → 08_run_model (→ 09_results, 10_validation,
   11_patient_outputs).
2. WARDEN API: `add_item(input={...})`, `add_tte(arm=, evts=, input={...})`,
   `add_reactevt(name_evt=, input={...})`. Expressions inside `input={}` are evaluated later, at WARDEN
   run time.
3. `df_pop` must be assigned to `globalenv()` for that delayed evaluation (`08_run_model.R`).
4. Reserved WARDEN names, never input variables: `arm_list`, `i`, `curtime`, `arm`, `evt`,
   `simulation`, `sens`, `npats`, `ipd`.
5. Seeds: seed × n_sim × 1007 + seed × npats × 349 must not overflow R's integer maximum; use seeds
   below 100 with large patient counts.
6. Drug prices: never compute drug cost by hand. Prices switch payer at `age_medicare` (`medicare`
   event) and accrue in `c_drug_com`/`c_drug_mcr`; price scenarios use `reprice()`.
7. In reactions, call `refresh_kidney(environment())` after anything that changes the eGFR slope and
   `refresh_hazards(environment())` after anything that changes event hazards; never edit pending event
   times by hand.
8. New parameters: a row in `build_param_lists()` (optional 8th and 9th elements are PSA and DSA
   indicators), a label in `PARAM_LABELS` (`09_results.R`), then `Rscript scripts/make_parameter_table.R`.
   `run_ckm_model(params = ...)` injects the lists into `input_block()` by value.
9. Run scripts write to `OUT_DIR` (`outputs/` for `hr`, `outputs_matched/` for `matched`; `CKM_OUT`
   overrides). Never hard-code "outputs/".
10. `add_item()` only evaluates a pipe left-hand side that is a symbol or an `add_item()`/`input_block()`
    call; assign other blocks to a variable first.
11. Record each design decision in `docs/DECISION_LOG.md` (new D-number, rationale, alternatives) and
    keep its index current.

## Known limitations

1. Monte Carlo error at 20,000 patients is small, but GLP-1 RA vs SoC sits near the threshold, so its
   sign is the least robust result. PSA at 1,000 patients per iteration slightly overstates parameter
   uncertainty.
2. Kidney calibration: the KFRE bands and the trial placebo slopes cannot both be matched (D-038); 5-year
   kidney failure at eGFR 45-59 is over-predicted.
3. Non-cardiovascular mortality (Gompertz) is not calibrated to a CKM-specific target.
4. The PREVENT 10-year risk is converted to an annual hazard assuming a constant hazard (slight upward bias).
5. Structural inputs without direct sources (recurrence and cardiovascular mortality multipliers,
   biomarker drift) carry wide DSA and PSA ranges.
6. Drug prices: rebates are confidential; the commercial SGLT2i price is the acquisition cost without
   rebate and the commercial GLP-1 RA price is a semaglutide net price (D-034, D-040).
7. Not modeled: societal perspective, adverse events, an upfront combination arm (combination only as
   add-on scenarios), network meta-analysis for the agents.

## External references

- WARDEN source (github.com/jsanchezalv/WARDEN): the Lin and Briggs cardiovascular case study was the
  template. A local copy linked as `WARDEN-ref` is read-only; never modify it (see `GEMINI.md`).
- 2026 AHA/ACC/ADA/ASN CKM guideline (Ndumele et al., Circulation 2026): CKM staging, PREVENT thresholds,
  treatment recommendations and economic value statements.
