# CKM-HEOR Model Specification

> **Version**: 1.1.0  
> **Last updated**: 2026-12-17  
> Decisions behind each element, with dates, sources and alternatives: [DECISION_LOG.md](DECISION_LOG.md).
> Every parameter with its value, distribution, range and source: [PARAMETER_SOURCES.md](PARAMETER_SOURCES.md).

---

## 1. Model Overview

| Attribute | Value |
|:---|:---|
| **Model type** | Individual-level discrete event simulation, continuous time |
| **Engine** | R 4.5.1, WARDEN 2.0.6; PREVENT verified against preventr 0.12.0 |
| **Condition** | Cardiovascular-kidney-metabolic (CKM) syndrome, stage 3 |
| **Clinical framework** | 2026 AHA/ACC/ADA/ASN CKM guideline (Ndumele et al.) |
| **Strategies** | SGLT2i + SoC vs GLP-1 RA + SoC vs SoC alone (class level); 8 agents as an exploratory analysis |
| **Co-primary analyses** | Kidney effects HR-derived (`CKM_ANALYSIS=hr`) and trial-slope-matched (`CKM_ANALYSIS=matched`) |
| **Perspective** | US health care sector |
| **Time horizon** | Lifetime (10 and 20 years as scenarios) |
| **Discounting** | 3% per year, costs and outcomes, continuous |
| **Currency** | 2025 USD (PCE health care price index) |
| **Threshold** | $120,000/QALY; results as ICERs, incremental net monetary benefit (INMB) and the efficient frontier |
| **Patients** | 20,000 per deterministic run, seed 42; common random numbers across strategies |

## 2. Population

Synthetic CKM stage 3 cohort (`R/02_population.R`): age, sex, BMI, systolic blood pressure, eGFR (truncated at 20 mL/min/1.73 m²), UACR, HbA1c consistent with diabetes status, total and HDL cholesterol, smoking, diabetes, statin and antihypertensive use, and CKD stage. Stage 3 means subclinical cardiovascular disease or a risk equivalent; the risk-equivalent flag is a PREVENT 10-year CVD risk of 20% or more or very high-risk CKD by KDIGO category. Stages 2 and 4a exist in the code but are not run in production.

## 3. Events

| Event | Type | Hazard or rule |
|:--|:--|:--|
| MI | Recurrent (cap 3) | PREVENT ASCVD × CHD share × recurrence multiplier (1.5 per prior MI) × treatment HR |
| Stroke | Recurrent (cap 3) | PREVENT ASCVD × stroke share × recurrence multiplier (1.3) × treatment HR |
| HF hospitalization | Recurrent (cap 5) | PREVENT HF × recurrence multiplier (2.0) × treatment HR |
| CKD progression | eGFR 60, 30, 15 | Crossing of the patient's linear eGFR trajectory; eGFR 45 marks stage 3b (cost only); eGFR 15 = kidney failure |
| Dialysis | At kidney failure | Starts at eGFR 15 (eGFR 10 or an age-dependent decision not to start, as scenarios) |
| CV death | Terminal | 0.3/0.7 × non-CV hazard × prior-event and CKD-stage multipliers × treatment HR |
| Non-CV death | Terminal | Sex-specific Gompertz hazard |
| Discontinuation | Once | Constant annual probability, then the effect wanes to zero over 1 year in 4 steps |
| Medicare | At age 65 | Drug prices switch from commercial to Medicare negotiated prices |
| Add-on start and stop | Scenarios | See section 5.3 |
| Annual update | Yearly | Age, biomarker drift, background cost, hazard refresh |

All hazards are piecewise constant. When the state changes, every hazard is recomputed and each pending event time is rescaled by λ_old/λ_new, which is exact for constant hazards. Reactions call `refresh_kidney()` after anything that changes the eGFR slope and `refresh_hazards()` after anything that changes event hazards (`R/06_reactions.R`).

## 4. Risk Equations and Natural History

### 4.1 PREVENT
Sex-specific PREVENT 10-year full equations (with UACR and HbA1c) for ASCVD, its CHD and stroke submodels, and HF (Khan et al. 2024); the HbA1c model is a scenario. Social deprivation enters through the missing-index term. The 10-year risk P gives an annual hazard −ln(1 − P)/10. Inputs are limited to the validated ranges; age is extrapolated beyond 79 years (capped at 79 in a scenario). The ASCVD hazard is split into MI and stroke in proportion to the CHD and stroke submodel hazards. HF events are costed as hospitalizations (half of incident HF as a scenario).

### 4.2 Biomarkers
Systolic blood pressure +0.5 mm Hg per year; HbA1c +0.1 percentage point per year with diabetes; both feed back into PREVENT, equally in every strategy. Treatment effects on blood pressure, glycemia and weight are not added because the trial HRs capture them.

### 4.3 Kidney function
Linear decline within eGFR bands: 0.608 × (UACR/30)^0.451 × exp(1.29z − 1.29²/2) × m × r mL/min/1.73 m² per year, with UACR floored at 3 mg/g, z a patient-level standard normal draw shared across strategies, m = 1.25 below eGFR 30, and r the treatment slope ratio. The reference decline, heterogeneity and m were fitted jointly to KFRE 2- and 5-year kidney failure by eGFR band and to the DAPA-CKD and FLOW placebo total slopes in simulated trial-like populations; both target sets cannot be met at once (see DECISION_LOG D-038). Transplant is not modeled.

### 4.4 Mortality
Non-CV death: 0.0001·e^(0.085·age) (men), 0.00006·e^(0.088·age) (women). CV death: 0.3/0.7 × the non-CV hazard, multiplied by 2.0 after MI, 2.5 after stroke, 3.0 after HF hospitalization, and 1.5, 2.5 and 4.0 in CKD stage 3, stage 4 and kidney failure. A scenario multiplies both baseline hazards by 0.7.

## 5. Treatment

### 5.1 Class-level effects (HR-derived analysis)

| Input | SGLT2i | GLP-1 RA |
|:--|:--|:--|
| MACE (MI, stroke) HR | 0.90 | 0.86 |
| HF hospitalization HR | 0.68 | 0.89 |
| CV death HR | 0.85 | 0.87 |
| eGFR slope ratio, HR-derived | 0.63 | 0.81 |
| eGFR slope ratio, trial-slope-matched | 0.709 | 0.575 |
| Annual discontinuation | 10% | 15% |
| Commercial price per year (before 65 y) | $4,250 | $6,830 ($5,205 with type 2 diabetes) |
| Medicare negotiated price per year (from 65 y) | $2,397 | $3,334 |

The effective HR is 1 + (HR − 1) × e, with e = 1 on treatment and waning linearly to 0 over 1 year after discontinuation. Patients do not restart or switch. SGLT2i stop at kidney failure (KDIGO 2024); GLP-1 RA continue (both stop at dialysis as a scenario). SoC (statin and ACE inhibitor or ARB, $1,200 per year) is the same in all strategies. The trial-slope-matched ratios reproduce the DAPA-CKD and FLOW total-slope differences at the trials' baseline eGFR and UACR (`set_kidney_matched()`).

### 5.2 Agents (exploratory)
Eight agents (empagliflozin, dapagliflozin, canagliflozin, sotagliflozin; semaglutide, liraglutide, dulaglutide, tirzepatide) take their HRs, kidney slope ratio and prices from `DRUG_SPECIFIC_INPUTS` (`R/01_parameters.R`), all other inputs from the class-level analysis. They run as 4 pairs; every agent vs SoC and all 16 SGLT2i-vs-incretin pairs follow from the per-arm results. Tirzepatide MACE and CV death come from the SURPASS-CVOT indirect comparison with the REWIND placebo arm (Sattar 2026), and the tirzepatide and dulaglutide kidney inputs from total eGFR slope ratios chained through REWIND (D-044, D-045).

### 5.3 Add-on therapy (scenarios)
Triggers, set by `addon_sglt2i`, `addon_glp1`, `addon_glp1_events` and `addon_sglt2i_uacr` (`maybe_start_addon()`):
- **Events** (first HF hospitalization or CKD stage 4): the SoC and GLP-1 RA arms add an SGLT2i (not at kidney failure); the SGLT2i arm adds a GLP-1 RA (not on dialysis).
- **Persistent albuminuria at 1 year**, with type 2 diabetes, on the arm's own drug, not on dialysis: baseline UACR × (1 − on-treatment reduction) ≥ 100 mg/g, the reduction being 35.1% for SGLT2i (DAPA-CKD) and 34% for GLP-1 RA (FLOW participants not on SGLT2i). The SGLT2i arm adds a GLP-1 RA; the GLP-1 RA arm adds an SGLT2i.

One add-on per patient. Its effects multiply those of the arm's own drug; it has its class discontinuation rate, stops at dialysis start, and is priced by payer (a GLP-1 RA added without diabetes at the non-diabetes price, with class effects). Scenarios: one-way add-on (SGLT2i at events in the SoC and GLP-1 RA arms; GLP-1 RA for albuminuria in the SGLT2i arm); identical triggers in all arms; the albuminuria trigger only; the event trigger only.

## 6. Costs and Utilities

- **Ongoing costs**: background spending ($7,859 per year + $269 per year of age above 50; MEPS 2022), SoC, drug cost by payer period (`c_drug_com`, `c_drug_mcr`; price scenarios via `reprice()`), add-on drug (`c_addon`), post-event care after a first MI, stroke or HF hospitalization, and CKD stage management (3a, 3b, 4; dialysis replaces the stage 4 cost).
- **Acute costs**: each MI, stroke and HF hospitalization (2022 National Inpatient Sample).
- **Utility**: 0.84 minus chronic decrements after a first MI (0.04), stroke (0.07), HF hospitalization (0.05), and for CKD stage 3 (0.02), stage 4 (0.05) and dialysis (a further 0.20); one-time QALY losses of 0.06, 0.15 and 0.10 at each MI, stroke and HF hospitalization. Weight-related utility gains are a scenario.

## 7. Analyses

- **Deterministic base case** (`analysis/run_base_case.R 3`) with patient-level output: event burden, threshold prices, subgroups (diabetes, eGFR, UACR, age, sex, risk equivalent, phenotype) with Monte Carlo SEs from per-patient paired differences.
- **Efficient frontier**: dominated and extendedly dominated strategies removed; frontier ICERs.
- **One-way sensitivity analysis** (`run_dsa.R`): 53 parameters at their bounds, same patients and seed as the base case.
- **Probabilistic sensitivity analysis** (`run_psa.R`): 500 iterations × 1,000 patients in 10 chunks; lognormal HRs, slope ratios and multipliers (log HRs correlated 0.5 within a class), gamma costs, beta utilities and probabilities; Medicare prices fixed.
- **Scenarios** (`run_scenarios.R 3 structural`): 29 structural scenarios (discounting, horizon, persistence, treatment effects, kidney calibration and effects, add-on therapy, drug use at kidney failure, dialysis, mortality, HF hospitalization share, PREVENT model and age cap, weight-related utility, optimized SoC, combined conservative); price scenarios and threshold prices computed exactly from the base case (`scripts/price_scenarios.R`).
- **Pathway decomposition** (`run_scenarios.R 3 pathways`, `scripts/pathway_decomposition.R`): the base-case increments split exactly over the MACE, HF hospitalization, CV death and kidney pathways by Shapley values over all 16 on/off combinations, with the drug cost without effect as its own component.
- **Agents** (`run_scenarios.R 3 agents`; `combine_results.R`).

## 8. Verification and Validation

- **Verification** (`tests/test_helpers.R`, `analysis/validate_minimal.R`, `R/10_validation.R`): unit checks of helper functions and add-on triggers; PREVENT vs preventr (relative error about 1e-11); 12 end-to-end checks of event rates, survival, ageing and arm ordering; simulated first-event incidence in SoC vs mean baseline PREVENT predictions; kidney decline vs KFRE by eGFR band and vs trial placebo slopes.
- **External validation**: SoC arm vs trial placebo arms, life expectancy by eGFR and albuminuria in a population-based CKD cohort, lifetime kidney failure by eGFR, and 5-year mortality and kidney failure in Medicare beneficiaries with CKD stage 3.

## 9. Running the Model

Run sizes come from `CKM_MODE` (`pilot` by default, `production`); outputs go to `outputs/` (HR-derived) or `outputs_matched/` (trial-slope-matched), or to `CKM_OUT`. Production runs use the GitHub Actions workflow `.github/workflows/ckm-run.yml` (`task=full`, `dsa-shards` or `targeted`), followed by `analysis/combine_results.R`.

## 10. Not Modeled

Societal perspective; adverse events and treatment disutilities; kidney transplant; a combination strategy from the start (combination only as add-on scenarios); network meta-analysis for the agents.
