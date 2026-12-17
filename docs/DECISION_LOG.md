# Decision Log — CKM-HEOR

> Tracks all architectural and clinical decisions with rationale and alternatives considered.

## Current entries

Entries are dated records and are not rewritten; a later entry on the same topic wins. New
decisions are appended with the next D-number, and this index is updated with them.

| Topic | Current | Earlier entries it replaces or updates |
|:--|:--|:--|
| Engine, comparison, arms, outcomes | D-001, D-002, D-004, D-005 | — |
| Population and stages | D-022, D-025, D-028 (Stage 3 only) | D-003 (three stage analyses) |
| Perspective, horizon, discounting | D-006 (its societal sensitivity analysis was never built), D-030 (horizon and discount scenarios) | — |
| Seeds, `df_pop` scope | D-007, D-008 | — |
| Events and hazards | D-010, D-013, D-019 | D-009 |
| PREVENT | D-011, D-012, D-037 (full model in the base case) | — |
| Kidney progression | D-038 (calibration), D-015 with D-042 (slope ratios; co-primary matched analysis) | D-014 calibration values |
| Waning, biomarkers | D-017, D-018 | — |
| Costs and utilities | D-039 (sources, 2025 USD), D-016 (kidney-failure cost replaces CKD 4 cost) | values in D-016 |
| Drug prices | D-029, D-034, D-040, D-046 (sotagliflozin) | Medicare-price scenario in D-030 |
| Production configuration | D-028 | D-023, sizes in D-026 |
| DSA, PSA, CEAC, frontier | D-020 (method; now 53 parameters), D-024, D-043 | — |
| Pathway decomposition | D-048 | — |
| Scenarios | D-041 (structural scenarios), D-047 (3 add-on scenarios, combined conservative; 29 in all), D-035, D-036 | lists in D-030 |
| Agents | D-021, D-026, D-032, D-044 (tirzepatide), D-045 (dulaglutide kidney) | D-033 (dulaglutide kidney) |
| Corrected class HRs | D-027 | — |
| Patient-level outputs, validation | D-031, D-049 (phenotype subgroups, subgroup SE) | — |

---

## D-001: Model Engine — WARDEN DES
**Date**: 2026-09-25  
**Decision**: Use WARDEN (v2.0.6) as the DES engine  
**Alternatives**:
- Standalone microsimulation (cycle-based) — rejected: reinvents PSA, discounting, parallelisation
- Custom DES from scratch — rejected: unnecessary given WARDEN exists and is CRAN-published

**Rationale**: WARDEN provides built-in PSA, discounting, CEAC, EVPI, parallelisation. Already has CVD case study (Lin & Briggs). NICE TSD-15 aligned. CRAN-published adds credibility.

---

## D-002: Comparison — Class-Level with Drug-Specific Scenarios
**Date**: 2026-09-25  
**Decision**: SGLT2i class vs GLP-1 RA class (base case); drug-specific as scenarios  
**Rationale**: Guideline gives class-level recommendations. Class-level is most defensible for policy questions. Drug-specific scenarios add granularity without weakening the primary analysis.

---

## D-003: Population — Three CKM Stage Analyses
**Date**: 2026-09-25  
**Decision**: Separate analyses for CKM Stages 2, 3 (primary), 4a  
**Rationale**: Stage 3 is most novel (few existing economic models). Stages 2 and 4a provide breadth. Shared parameter architecture minimises extra work.

---

## D-004: Outcomes — Core Only
**Date**: 2026-09-25  
**Decision**: MACE (MI, stroke, CV death), HF hospitalisation, CKD progression → ESKD, all-cause mortality  
**Alternatives**: T2D, AF, weight/BMI, MASLD/MASH — deferred for model parsimony  
**Rationale**: All core outcomes have strong class-level trial evidence for both drug classes. Lean model is more defensible and faster to validate.

---

## D-005: Arms — 3-Arm Structure
**Date**: 2026-09-25  
**Decision**: SGLT2i+SoC vs GLP-1 RA+SoC vs SoC alone  
**Rationale**: Enables both individual ICERs (each vs SoC) and head-to-head comparison. More informative than 2-arm.

---

## D-006: Perspective & Horizon
**Date**: 2026-09-25  
**Decision**: US healthcare payer + lifetime (base); 10-year and societal (sensitivity)  
**Rationale**: Standard for US HTA. Guideline uses $120K/QALY WTP threshold. 10-year matches PREVENT equations.

---

## D-007: Seed Constraint
**Date**: 2026-09-25  
**Decision**: Use seed ≤ 100 for WARDEN  
**Rationale**: WARDEN's internal seed calculation (seed × n_sim × 1007 + seed × npats × 349) can overflow R's integer.max with large seeds. Discovered during pilot testing.

---

## D-008: df_pop Global Scope
**Date**: 2026-09-25  
**Decision**: Assign df_pop to globalenv() inside run_ckm_model()  
**Rationale**: WARDEN evaluates delayed expressions in an environment chain that doesn't reliably capture function-local variables. Assigning to globalenv() ensures df_pop is visible during expression evaluation. Known WARDEN pattern from Lin & Briggs vignette (which uses global scope directly).

---

## D-009: Non-Recurrent Events (Pilot)
**Date**: 2026-09-25  
**Decision**: MI, stroke, HF fire only once per patient in pilot  
**Rationale**: Simplifies reactions; post-event mortality acceleration captures the recurrence-related risk. Recurrent events planned for production version.

---

## D-010: Recurrent Events (supersedes D-009)
**Date**: 2026-09-27  
**Decision**: MI, stroke and HF are recurrent (caps 3/3/5) with compounding hazard multipliers per prior event (`rr_recur_*`, PSA/DSA-varied). The multiplier is held as patient state (`rr_state`) so yearly age updates keep it; previously each age update recomputed the PREVENT hazard without it and silently undid the recurrence elevation within a year.

---

## D-011: PREVENT Validation Method
**Date**: 2026-09-28  
**Decision**: Validate against `preventr`'s internal, unrounded scoring (`prep_terms()` + `run_models(dp = 12)`) rather than `estimate_risk()`, across base and HbA1c models, both sexes, and the ASCVD, HF, CHD and stroke equations.  
**Rationale**: `estimate_risk()` rounds to 3 decimals, which alone produces >1% relative error for risks below ~5% and caused the apparent failures (patients 1 and 5). Unrounded agreement is ~1e-11; coefficient tables are identical.

---

## D-012: PREVENT Inputs Outside Validated Ranges
**Date**: 2026-09-28  
**Decision**: Winsorise SBP, TC, HDL, BMI, eGFR and HbA1c to PREVENT's validated ranges before scoring; do not clamp age.  
**Alternatives**: Linear extrapolation of all predictors (rejected: spline terms such as BMI ≥ 30 would extrapolate far beyond the data, e.g. BMI 50); clamping age at 79 (rejected: removes all ageing effect after 79).  
**Rationale**: Patients age to 100 in a lifetime model, so age must be extrapolated; the extrapolated risk is smooth and monotone to age 100 (tested).

---

## D-013: MI/Stroke Split from PREVENT CHD and Stroke Sub-models
**Date**: 2026-09-28  
**Decision**: Total ASCVD hazard is split into MI and stroke using the patient-specific ratio of the PREVENT CHD and stroke equations (≈56% MI on average in Stage 3), replacing a fixed 60/40 split.  
**Alternatives**: Use CHD and stroke hazards directly (rejected: separately fitted models sum to ~110% of the ASCVD hazard, inflating MACE).

---

## D-014: Kidney Progression — Continuous eGFR Trajectory, Calibrated to KFRE
**Date**: 2026-09-28  
**Decision**: Each patient follows a linear eGFR trajectory with slope = `egfr_decline_ref` × (UACR/30)^0.451 × mean-one lognormal heterogeneity (SD 1.5). CKD progression events fire at eGFR 60, 30 and 15 (ESKD). `egfr_decline_ref` (0.65 mL/min/yr) and the heterogeneity SD were calibrated so that the model's death-free 2- and 5-year kidney failure risk in patients with eGFR < 60 matches the 4-variable KFRE (North American calibration).  
**Previous approach and why it changed**: (1) the `ckd_prog` reaction advanced stage 1 to a non-existent stage "2", scheduled stage 3 → 4 at +0.1 years, used the untreated slope after the first progression, and scheduled ESKD independently of CKD stage; (2) decline rates (1.0/2.5/4.0 mL/min/yr by stage, SD 0.3) were trial-placebo rates for heavily albuminuric populations and gave a 5-year kidney failure risk of 18.6% vs 6.2% by KFRE and ~43% lifetime ESKD in SoC. The calibrated model gives 4.3% vs 4.4% (5-year) and ~8–10% lifetime ESKD in Stage 3 SoC.  
**External check**: implied mean slope 3.1 mL/min/yr at UACR 950 mg/g (DAPA-CKD placebo ≈3.6); 1.9 at UACR 330.  
**Known limitation**: under-predicts in eGFR 20–30 (5-year 11.7% vs 17.9%) and over-predicts in eGFR 45–60 (2.4% vs 1.1%); a stage-specific rate fit subgroups better but was not identifiable from two targets.

---

## D-015: Treatment Effect on Kidney Progression as a Slope Ratio
**Date**: 2026-09-28  
**Decision**: Treatment multiplies the chronic eGFR slope by a ratio equal to the meta-analytic kidney-progression HR: SGLT2i 0.63 (SMART-C 2022), GLP-1 RA 0.81 (Badve et al. 2024). Time to an eGFR threshold scales with 1/slope, so the slope ratio reproduces the HR for crossing a threshold.  
**Previous approach**: an absolute slope reduction (1.5 and 0.87 mL/min/yr) subtracted from the decline and floored at 0.1, which made SGLT2i slow decline ~10-fold in patients with preserved eGFR (1.0 − 1.5 → 0.1).  
**Rationale**: Same method and comparable endpoints for both classes; proportional effects are consistent with trial subgroup findings across baseline eGFR.

---

## D-016: ESKD Costs and Utility
**Date**: 2026-09-28  
**Decision**: ESKD annual cost (USRDS total per-patient spending) replaces the CKD 4 management cost; the ESKD utility decrement is applied on top of the CKD 4 decrement (0.84 − 0.05 − 0.20 = 0.59, consistent with dialysis utilities of 0.56–0.58).  
**Previous approach**: ESKD cost was added on top of CKD 4 cost (double counting ~$15K/yr).

---

## D-017: Treatment Discontinuation Waning
**Date**: 2026-09-28  
**Decision**: Drug cost stops at discontinuation; the treatment effect (all event HRs and the eGFR slope ratio) wanes linearly to zero over `tx_wane_years` (1 year; DSA 0–2), implemented as 4 equal steps evaluated at interval midpoints (retained effect 0.875, 0.625, 0.375, 0.125, then 0). Effective HR = 1 + (HR − 1) × retained fraction.  
**Alternatives**: 50%/50% two-step (coarser); per-age-update interpolation (ties waning resolution to the yearly age cycle).  
**Rationale**: The step schedule has the same average retained effect (0.5) as continuous linear waning. Pending exponential events are rescaled exactly at each step.

---

## D-018: Dynamic Biomarkers — Natural History Only
**Date**: 2026-09-28  
**Decision**: At each yearly update, SBP rises by `sbp_drift` (0.5 mmHg/yr) and HbA1c in diabetes by `hba1c_drift_dm` (0.1%/yr) in all arms equally; eGFR follows the arm-specific trajectory. Treatment effects on SBP, HbA1c and BMI are **not** fed into PREVENT.  
**Rationale**: Treatment benefit is applied through trial HRs, which already include risk-factor-mediated benefit; lowering SBP/HbA1c/BMI in treated arms as well would double count. The eGFR pathway is kept because kidney-mediated CV risk accrues mainly beyond trial follow-up.

---

## D-019: Hazard Updating by Exact Rescaling; Common Random Numbers
**Date**: 2026-09-28  
**Decision**: All event hazards are exponential between state changes; every change (ageing, biomarker drift, new event, CKD stage, waning) recomputes hazards and rescales each pending event time by h_old/h_new. Prior MI/stroke/HF and CKD stage now update CV death risk immediately, not at the next yearly update. A single arm-generic event definition draws initial times in the same order in every arm, so WARDEN's per-patient seed gives common random numbers across arms (and across DSA analyses).

---

## D-020: DSA via WARDEN's Built-in Mechanism; INMB Tornado
**Date**: 2026-09-28  
**Decision**: One-way DSA uses `input_block(dsa_names = c("DSA_min","DSA_max"))` with `sensitivity_bool = TRUE`; every parameter with `dsa_indicators = 1` is varied (50 parameters, 100 analyses). Tornado diagrams plot INMB at $120,000/QALY; ICER tornados are produced only for comparisons whose base case is in the NE quadrant.  
**Rationale**: SGLT2i dominates GLP-1 RA head-to-head, so ICERs are negative and non-monotone there; INMB is well-defined in every quadrant. Structural assumptions (recurrence and CV-mortality multipliers, waning period, kidney calibration, discount rates) were parameterised so they appear in the tornado.

---

## D-021: Drug-Specific Scenario Inputs
**Date**: 2026-09-28  
**Decision**: Each drug's HRs come from its own placebo-controlled trial in a population without established HF: empagliflozin (EMPA-REG OUTCOME; kidney: EMPA-KIDNEY), dapagliflozin (DECLARE-TIMI 58; kidney: DAPA-CKD), semaglutide (SELECT; kidney: FLOW), liraglutide (LEADER; kidney: LEADER renal). Primary scenario empagliflozin vs semaglutide; secondary dapagliflozin vs liraglutide.  
**Corrections to the handoff table**: DECLARE CV death HR is 0.98 (not 0.83, which is DAPA-HF); SELECT MACE HR is 0.80 (0.74 is SUSTAIN-6); LEADER HHF HR is 0.87 (not 0.93); empagliflozin HHF 0.65 is from EMPA-REG, not EMPEROR. Semaglutide cost uses the 2023 US net price $8,604 cited in the 2026 CKM guideline (Hennessy et al.).

---

## D-022: Population Generator Consistency
**Date**: 2026-09-28  
**Decision**: eGFR drawn from a truncated normal with lower bound 20 (was clamped at 15, leaving ~1.5% of Stage 3/4a patients at eGFR exactly 15, i.e. at kidney failure at baseline); HbA1c redrawn in the non-diabetic range (4.8–6.4%) for patients without diabetes (previously ~7.5% regardless of diabetes status, which inflated PREVENT's HbA1c-without-diabetes term).

---

## D-023: Production Configuration
**Date**: 2026-09-28  
**Decision** (agreed with the project lead):
- Deterministic base case and scenarios: 5,000 patients per stage (single run each; removes the Monte Carlo ambiguity in Stage 2 SGLT2i vs SoC).
- DSA: 500 patients; 14 parameters — drug costs, MACE / HF / CV-death HRs for both classes, both eGFR slope ratios, reference eGFR decline, ESKD cost, GLP-1 RA discontinuation, waning period. Selected from the drivers of the pilot 50-parameter DSA plus the MACE HRs for face validity.
- Discount rates (0% and 5%, costs and outcomes together) reported as scenarios, not in the tornado.
- PSA: 500 iterations × 500 patients per stage, run as 5 chunks of 100 iterations with seeds 101, 103, 107, 109, 113. Distinct primes above the chunk size ensure no two chunks share a PSA parameter draw (WARDEN seeds simulation s with s × 1007 × seed).
- Compute: GitHub Actions, single core per job, private repository; laptop runs remain possible with the same scripts.  
**Rationale**: At 500 patients per iteration, within-iteration Monte Carlo SE of INMB (~$2.4K for SGLT2i vs SoC in Stage 3) is smaller than the parameter-driven spread, so PSA conclusions are informative, though the spread is somewhat overstated. Chunking keeps every job far below GitHub's 6-hour limit and makes failures cheap to re-run.

---

## D-024: CEAC Computed Directly
**Date**: 2026-09-28  
**Decision**: The CEAC is computed as the share of iterations in which each strategy has the highest net monetary benefit, replacing `WARDEN::ceac_des()`, which counts a strategy only when its total NMB is positive and so returns 0 for every arm at low WTP.

---

## D-025: Primary Manuscript Focus on CKM Stage 3
**Date**: 2026-10-01  
**Decision**: Primary manuscript, core tables, and scenario expansions focus exclusively on CKM Stage 3. Stages 2 and 4a results from the production GitHub Actions run are retained for exploratory/supplementary reference.  
**Rationale**:
- **Methodological defensibility**: PREVENT risk equations were developed and validated specifically for *primary prevention* (predicting first ASCVD/HF events). Applying PREVENT to Stage 4a (established clinical ASCVD) is an unvalidated extrapolation prone to reviewer challenge. Stage 2 features low absolute 10-year event rates, rendering lifetime expensive pharmacotherapy sensitive to minor assumptions and near the WTP threshold ($98k/QALY).
- **Clinical alignment**: 2026 AHA/ACC/ADA/ASN CKM Guideline designates Stage 3 (subclinical CVD: elevated PREVENT risk >=7.5-10%, CAC > 0, elevated hs-cTn/NT-proBNP, high-risk CKD) as the primary battleground for initiating SGLT2i and GLP-1 RA.
- **Economic stability**: In Stage 3, SGLT2i demonstrates stable dominance over GLP-1 RA (higher QALYs, lower cost) and strong cost-effectiveness vs SoC ($73,796/QALY vs $120,000 WTP).

---

## D-026: Expansion of Drug-Specific Scenarios to 8 Agents (16 Head-to-Head Pairings)
**Date**: 2026-10-01  
**Decision**: Expand drug-specific scenario analyses in Stage 3 from 4 drugs (4 pairings) to 8 drugs across 16 pairwise combinations (4 SGLT2i × 4 Incretin/GLP-1 RAs), evaluated deterministically at 5,000 patients:
1. **SGLT2 inhibitors (4)**:
   - Empagliflozin (*EMPA-REG OUTCOME / EMPA-KIDNEY*): MACE HR 0.86, HHF HR 0.65, CV death HR 0.62, kidney progression HR 0.71. Net cost $4,600/yr (range: $2,364 Medicare MFP to $7,500 WAC).
   - Dapagliflozin (*DECLARE-TIMI 58 / DAPA-CKD*): MACE HR 0.93, HHF HR 0.73, CV death HR 0.98, kidney progression HR 0.56. Net cost $5,000/yr (range: $2,142 Medicare MFP to $7,000 WAC).
   - Canagliflozin (*CREDENCE / CANVAS Program*): Landmark dedicated renal trial CREDENCE (primary composite renal HR 0.70 [0.59–0.82], HHF HR 0.61, CV death HR 0.78, CANVAS 3P-MACE HR 0.86). Net cost $4,000/yr (range: $1,800 generic parity to $6,500 WAC).
   - Sotagliflozin (*SCORED / SOLOIST-WHF*): Dual SGLT1/2 inhibitor in CKD + T2D matching Stage 3 (published coprimary 3P-MACE HR 0.84 [0.72–0.99], HHF HR 0.66 [0.53–0.82], CV death HR 0.90 [0.73–1.12], renal composite HR 0.71 [0.46–1.08]). Net cost $4,800/yr (range: $2,400 to $7,500 WAC).
2. **Incretins / GLP-1 and Dual GIP/GLP-1 Receptor Agonists (4)**:
   - Semaglutide (*SELECT / FLOW*): 3P-MACE HR 0.80, HF composite HR 0.82, CV death HR 0.85, FLOW primary kidney composite HR 0.76 (0.64–0.89). Net cost $8,604/yr (range: $3,288 Medicare MFP 2027 to $11,628 WAC).
   - Liraglutide (*LEADER / LEADER renal*): 3P-MACE HR 0.87, HHF HR 0.87, CV death HR 0.78, persistent creatinine doubling HR 0.89. Net cost $7,100/yr (range: $3,000 generic to $12,660 WAC).
   - Dulaglutide (*REWIND / AWARD-7*): 68.5% primary prevention without prior CVD (ideal Stage 3 match; 3P-MACE HR 0.88, HHF HR 0.93, CV death HR 0.91, composite renal HR 0.84). Net cost $6,500/yr (range: $3,000 statutory discount to $11,000 WAC).
   - Tirzepatide (*SURPASS program / SUMMIT*): Dual GIP/GLP-1 receptor agonist; SURPASS pre-specified meta-analysis (Sattar 2022 Nat Med: MACE-4 HR 0.80 [0.57–1.11], HHF HR 0.67 [0.26–1.70], CV death HR 0.90 [0.50–1.61]) and SURPASS-4 kidney composite HR 0.58 [0.43–0.80]. Net cost $9,200/yr (range: $4,000 IRA benchmark to $13,000 WAC).
**Rationale**: Enables comprehensive comparative value mapping across all major approved cardioprotective and nephroprotective incretins and SGLT2 inhibitors in CKM Stage 3. Per Decision D-015, the trial composite renal outcome HR is used as a surrogate proxy for the relative attenuation of the chronic eGFR decline slope. Deterministic evaluation at 5,000 patients avoids lengthy PSA re-runs while offering complete 4×4 head-to-head resolution.

---

## D-027: Class-Level Hazard Ratios Corrected to Their Source Meta-Analyses
**Date**: 2026-10-14  
**Decision**: Three class inputs did not match the cited meta-analyses and were corrected (external pre-submission review, item 7.2):
- SGLT2i CV death 0.84 (0.76–0.93) → **0.85 (0.78–0.93)**, McGuire et al. JAMA Cardiol 2021.
- GLP-1 RA HF hospitalisation 0.91 (0.83–1.00) → **0.89 (0.82–0.98)**, Sattar et al. Lancet Diabetes Endocrinol 2021.
- GLP-1 RA CV death 0.88 (0.82–0.94) → **0.87 (0.80–0.94)**, Sattar et al. 2021 (0.88 was all-cause death).
- Badve et al. is Lancet Diabetes Endocrinol 2025;13:15–28 (not 2024); its composite kidney HR 0.81 (0.72–0.92) is unchanged.  
**Effect** (pilot, 500 patients): SGLT2i vs GLP-1 RA INMB about −$1.1K, SGLT2i vs SoC about −$0.4K; conclusions unchanged.  
**Note**: D-025 describes Stage 3 with a PREVENT 7.5–10% threshold; the 2023 advisory defines Stage 3 as subclinical CVD or risk equivalents (very-high-risk CKD; predicted 10-year CVD risk ≥20%). See D-031.

---

## D-028: Revision Production Configuration (Stage 3 Only)
**Date**: 2026-10-14  
**Decision**:
- Every deterministic run (base case, scenarios, agents, DSA) at **20,000 patients**, seed 42, so the DSA is centred on the base case and one base case appears everywhere (review items 9.1, 9.6, 12.1, 16.3).
- PSA: **500 iterations × 1,000 patients**, 10 chunks of 50 (seeds 101–149, distinct primes above the chunk size).
- One-way DSA over **all 48 uncertain parameters** (everything with DSA bounds except discount rates and time horizon, which are scenarios), split round-robin into 12 shards (review item 9.3). Tornados show the top 15.
- GitHub Actions: two R processes per job (both vCPUs; billing is per job minute). The base case, which keeps the patient-level event log (~5 GB at 20,000 patients), runs alone in its job.
- Stages 2 and 4a are not rerun (manuscript is Stage 3 only, D-025).  
**Rationale**: Halves Monte Carlo error versus 5,000 patients (ICER SE ≈ $3.5K) within the free Actions allowance (~1,150 billed minutes).

---

## D-029: Drug Acquisition Cost in Its Own Accumulator; Exact Threshold Prices
**Date**: 2026-10-14  
**Decision**: Drug cost moved from `c_default` to a separate ongoing accumulator `c_drug` (stops at discontinuation or death). Total costs are unchanged (verified identical to 10 decimals). Because drug cost is linear in the annual price, INMB(p) = INMB(p₀) − (p − p₀)·D with D = discounted drug cost / p₀, giving exact break-even prices at $100K/$120K/$150K per QALY without extra runs (`threshold_prices()`, review item 9.7).

---

## D-030: Structural Scenarios Added
**Date**: 2026-10-14  
**Decision**: Discount 0%/5%; Medicare negotiated prices (SGLT2i $2,364/y = 2026 empagliflozin MFP $197/30 days; GLP-1 RA $3,288/y = 2027 semaglutide MFP $274/30 days); 10- and 20-year horizons (new `horizon_years` parameter and `horizon` event); full persistence (no discontinuation); no CV-death treatment effect; equal kidney effect (GLP-1 RA slope ratio = SGLT2i); no kidney effect (both slope ratios 1). A chronic-eGFR-slope-ratio scenario is coded but switched off (`CHRONIC_SLOPE_RATIOS` in `analysis/run_scenarios.R`) until the trial placebo chronic slopes are confirmed from full texts; the slope differences alone (EMPA-KIDNEY 1.37, DAPA-CKD 2.26 in T2D, FLOW 1.16 total) cannot be converted to ratios without them.  
**Rationale**: Answers review items 7.1 and 9.8 with scenarios that need no new evidence: if SGLT2i still dominates GLP-1 RA with equal or no kidney effect, the conclusion does not rest on the HR-as-slope-ratio mapping.

---

## D-031: Patient-Level Outputs, Subgroups and External Validation
**Date**: 2026-10-14  
**Decision**: The base case keeps the WARDEN event log and writes one row per patient and arm (`R/11_patient_outputs.R`, `patient_level_stage3.csv.gz`). From it: subgroups (diabetes, eGFR <45/45–59/≥60, UACR <30/30–299/≥300, age <65/≥65, sex, Stage 3 risk-equivalent), event burden (% with ≥1 event, events per 100 patients and per 100 patient-years over 5 years, kidney failure, CV death, undiscounted life expectancy), and validation (simulated 10-year first-event incidence in SoC vs mean baseline PREVENT prediction for the same patients). Baseline PREVENT risks use `preventr::estimate_risk()` (HbA1c model, inputs clamped to validated ranges). Stage 3 risk-equivalent = KDIGO very-high-risk CKD (G4–5; G3b A2–3; G3a A3) or PREVENT 10-year total CVD ≥20%.  
**Pilot finding**: 10-year first MI/stroke 14.6% vs PREVENT ASCVD 15.3%; first HF hospitalisation 16.8% vs PREVENT HF 17.2%; 67% meet a risk-equivalent.

---

## D-032: Agent-Level Results From Four Runs
**Date**: 2026-10-14  
**Decision**: Each arm is simulated independently with common random numbers, so an arm's result depends only on its own inputs. The 8 agents are run as 4 pairs (empagliflozin/semaglutide, dapagliflozin/liraglutide, canagliflozin/dulaglutide, sotagliflozin/tirzepatide); every agent vs SoC and all 16 SGLT2i-vs-incretin pairs are computed from the per-arm results (`combine_results.R` checks the SoC arm is identical across runs). Presented as exploratory (naive cross-trial inputs).

---

## D-033: Dulaglutide and Semaglutide Kidney Inputs Aligned With the Publications
**Date**: 2026-10-16  
**Decision**: Dulaglutide kidney slope ratio 0.84 (0.74–0.95) → 0.85 (0.77–0.93), the REWIND renal analysis composite renal outcome HR (Gerstein, Lancet 2019;394:131–138); semaglutide FLOW range 0.64–0.89 → 0.66–0.88 (point estimate 0.76 unchanged). Only the canagliflozin/dulaglutide agent run depends on these values (agent runs are deterministic; the class-level base case, DSA and PSA do not use agent inputs). Agent runs part 2 of 2 rerun on the laptop at production size (20,000 patients, same seed, 19 min) and merged; part 1 rerun as a reproducibility check. The empagliflozin/semaglutide run, all SoC arms and both part-1 runs reproduced the cloud run 38523665536 exactly. Effect: dulaglutide INMB vs SoC −$13,278 → −$13,702; SGLT2i-agent pairs vs dulaglutide +$423 each; no qualitative change.

---

## D-034: Drug Prices by Payer and Age (Second Pre-Submission Review)
**Date**: 2026-10-23  
**Decision**: Drug prices depend on the payer, set by age: commercial price before 65, Medicare price from 65 (`age_medicare`; a deterministic `medicare` event switches the price). Drug cost accrues in two accumulators (`c_drug_com`, `c_drug_mcr`), so results at any price set are exact without new runs (`reprice()`, `threshold_prices()` by payer basis; `scripts/price_scenarios.R`). About half of discounted drug spending falls before 65 (mean age 62).
- SGLT2i commercial: $4,250/y, brand acquisition cost without rebate (mean of empagliflozin $11.19 and dapagliflozin $12.08 per tablet, CMS NADAC 21 Oct 2026). The previous $4,800 "net" price exceeded the brand acquisition cost and could not be defended. Medicare: empagliflozin MFP $197/30 days = $2,397/y (fixed in the PSA).
- GLP-1 RA commercial: $6,830/y, semaglutide net price from SSR Health used in the ICER obesity final report (16 Dec 2025); range $4,188 (self-pay $349/mo) to $8,100 (Ozempic list price $675/mo from 1 Jan 2027). Medicare: semaglutide MFP $274/30 days = $3,334/y from 1 Jan 2027 (annualised ×365/30 instead of ×12).
- The reviewer's $245/month Medicare price applies only to obesity use under the Medicare GLP-1 Bridge (Jul 2026–Dec 2027, outside Part D); the Part D component of the BALANCE model (diabetes uses included) was postponed indefinitely in April 2026 (KFF, 11 May 2026). Medicaid $245/month applies in participating states. Both enter as price scenarios, not the base case.
- Generic dapagliflozin (FDA approval 7 Apr 2026; NADAC $0.18 per tablet, $67/y) is a scenario; the base case keeps brand prices, which works against SGLT2i.
**Alternatives considered**: all-Medicare base (public prices, but ignores half of drug spending before 65); keep $7,500 (93% of the 2027 list price).

---

## D-035: Structural Scenarios for the Second Review; SGLT2i Stopped at Kidney Failure
**Date**: 2026-10-23  
**Decision**: Base case: SGLT2i stops at kidney failure (KDIGO 2024; no waning; `stop_sglt2i_at_kf`; continued for life in a scenario). New scenario switches, all off in the base case: add-on SGLT2i at first HF hospitalization or CKD stage 4 in the SoC and GLP-1 RA arms (effects multiply; own discontinuation; `addon_sglt2i`); background mortality multiplier (`bg_mort_mult` 0.7 = Gompertz read as all-cause, split 70/30); kidney effect only with UACR ≥30 or eGFR <60; share of incident HF hospitalized (0.5; see D-036); weight-related utility gain (GLP-1 RA 0.009, SGLT2i 0.002; see D-036); PREVENT age cap 79; optimized SoC (SBP ≤130 on treatment, statin for all, total cholesterol −25% when newly started). Parameter scenarios: SGLT2i effects without ASCVD (McGuire 2021: MACE 0.94, HHF 0.63, CV death 0.95); GLP-1 RA effects from FLOW (MACE 0.82, HF events 0.73, CV death 0.71, total eGFR slope ratio ~0.65); real-world discontinuation (Bowe 2025, Medicare Advantage: 1-year discontinuation SGLT2i 53.0%, GLP-1 RA 62.4%, applied every year); a combined conservative scenario (add-on, mortality 0.7, HF 0.5, no-ASCVD SGLT2i effects, FLOW GLP-1 RA effects, weight utility). The "no CV death effect" scenario is the mediated-only pathway (benefit on CV death only through fewer events and slower CKD). The Medicare-price scenario run is replaced by exact price scenarios. An acute eGFR dip scenario was tried and dropped: the dip pushes patients across eGFR 60 at once and the trial kidney HRs used already include it.  
**PSA**: kidney-decline heterogeneity and UACR exponent now varied; log HRs for MACE, HF hospitalization and CV death correlated within class (ρ = 0.5, marginals unchanged; `correlate_log_hrs()`).  
**Agents**: semaglutide inputs from FLOW (T2D and CKD) instead of SELECT; tirzepatide MACE 0.81 (0.70–0.94) = SURPASS-CVOT 0.92 vs dulaglutide × REWIND 0.88; agent prices from CMS NADAC (generic dapagliflozin $67/y and generic liraglutide $3,196/y; empagliflozin $4,084/y; dulaglutide $6,690/y = NADAC × semaglutide net-to-NADAC ratio) and ICER (tirzepatide $7,973/y).  
**Runs**: 20 structural scenarios in 10 parts, DSA 50 parameters in 26 shards (13 jobs).

---

## D-036: Scenario Inputs Checked Against Primary Sources Before the R2 Production Run
**Date**: 2026-10-23  
**Decision**: Every new R2 input was checked against its primary source before the production run. Confirmed unchanged: FLOW (Perkovic 2024, Table 2: eGFR slope −2.19 vs −3.36 mL/min/1.73 m² per year, ratio 0.65; MACE 0.82, CV death 0.71; Pratley 2024 HF events 0.73, 0.58–0.92); McGuire 2021 without ASCVD (MACE 0.94, 0.83–1.07; HHF 0.63, 0.50–0.80; CV death 0.95, 0.77–1.17); Bowe 2025 (1-year persistence 47.0% SGLT2i, 37.6% GLP-1 RA; 45-day gap); SURPASS-CVOT 0.92 (95.3% CI 0.83–1.01) × REWIND 0.88 → tirzepatide 0.81 (0.70–0.94); DAPA-CKD slopes (Heerspink 2021: total 0.95; chronic 2.26 with T2D, 1.29 without); Bagust and Beale 2005 (Table 3, TTO model: −0.0061 per BMI unit above 25, SE 0.001). Background-mortality multiplier 0.7: major cardiovascular diseases (I00–I78) caused 28.6% of US deaths in 2022 and 26–29% at ages 55–84 (NVSR 74(4), Table 9), so 0.7 approximates a cardiovascular-deleted life table (the reviewer asked for cause-deleted life tables, not for this split).  
Changed: (1) share of incident HF hospitalized 0.7 → 0.5: 52.8% of incident HF in the Veterans Health Administration was diagnosed in acute care, inpatient or emergency department (Tisdale 2023, JACC Heart Fail, PMID 36881392), so 0.7 overstated hospitalization; the lower share is also more conservative for SGLT2i. (2) SGLT2i weight-related utility 0.004 → 0.002: the earlier "about 2 kg" had no source; the placebo-adjusted weight change in the SGLT2i trial in T2D and CKD is −0.80 kg (CREDENCE), matching FLOW for GLP-1 RA (−4.10 kg, 1.46 BMI units, 0.009 unchanged).


---

## D-037: PREVENT Full Model in the Base Case (Third Pre-Submission Review)
**Date**: 2026-11-09  
**Decision**: MI, stroke and HF hazards now come from the PREVENT full model (UACR and HbA1c; social deprivation index missing, as in preventr when no ZIP code is given; `prevent_full = 1`). Coefficients copied from preventr `full_10yr`; the model matches preventr to ~1e-10 for ASCVD, HF, CHD and stroke (`validate_prevent_equations()`). UACR below 3 mg/g (6.9% of the cohort, where the generator truncates at 0) is set to 3, as in the kidney trajectory. The HbA1c model (R2 base case) is a scenario. Baseline PREVENT risks and the risk-equivalent flag use the same model.  
**Why**: the reviewer noted (round 1 Majors 4-5, R3) that the direction of the HbA1c-only simplification is uncertain in the head-to-head; the cohort is defined largely by albuminuria, and a full rerun was planned anyway.

---

## D-038: Kidney Decline Recalibrated to KFRE by eGFR Band and Trial Placebo Slopes
**Date**: 2026-11-09  
**Decision**: `scripts/calibrate_kidney.R` fits the reference decline, its heterogeneity and band multipliers (equal-weight least squares on log ratios) to (1) death-free 2- and 5-year KFRE kidney failure in eGFR 45-59, 30-44 and 20-29, and (2) placebo eGFR slopes in populations with the DAPA-CKD (3.83; eGFR 43.1 ± 12.4, UACR median 949, IQR 477-1885) and FLOW (3.36; eGFR 47.0 ± 15.2, UACR median 568, 5th-95th 51-3225) baseline kidney function. Alberta life expectancy and lifetime kidney failure and USRDS 5-year outcomes are held back as validation. Result: reference 0.608, SD log 1.29, decline ×1.25 below eGFR 30 (×1 at 30-44, constrained monotone); loss 0.44 vs 0.84 for the R2 values. KFRE within 20% in every band except 5-year risk at 45-59 (+75%, was +101%); trial slopes −15% and −19%.  
**Findings**: (a) The reviewer's "untreated decline about half the trial placebo slope" compared trial placebo slopes with simulated patients who meet the entry criteria but have far lower albuminuria (mean UACR 264 and 219 vs trial medians 949 and 568). Standardized to the trials' baseline eGFR and UACR, the R2 values gave −11% and −15%. (b) No parameter set matched both target sets: matching every KFRE band needs a decline about half the trial slopes; matching the trial slopes over-predicts 5-year kidney failure at eGFR 45-59 by 70-90% (profile over SD log 0.5-1.6, one rate and rates by band). Narrower heterogeneity fits worse. Trial enrichment for progression is the likely reason.  
**Scenarios**: R2 calibration (one rate, 0.65/1.5); trial-slope-matched slope ratios 0.709 (SGLT2i) and 0.575 (GLP-1 RA) = 1 − trial total-slope difference / model untreated decline in the trial-standardized populations (`scripts/kidney_slope_check.R`).

---

## D-039: Costs Re-Sourced and Inflated to 2025 USD
**Date**: 2026-11-09  
**Decision**: Every non-drug cost has a cited source and year, inflated with the PCE health care price index (BEA; FRED DHLCRG3A086NBEA: 2012 94.485, 2019 103.688, 2022 112.045, 2025 120.920). Acute MI, cerebral infarction and HF: HCUP Statistical Brief #316 (2022 NIS, Table 1), aggregate cost / stays ($28,062, $20,185, $16,608). Post-event annual: Ward et al. J Med Econ 2014 state costs (2012 USD; MI and HF $1,904, ischemic stroke $15,541). CKD added cost: Tisdale et al. J Gen Intern Med 2022 from Erickson 2013 (2019 USD; 3a $196, 3b $482, 4 and kidney failure without dialysis $625 per month); stage 3 is split at eGFR 45 (`egfr45` event). Dialysis: USRDS 2024 ADR, Medicare FFS in-center hemodialysis $99,369 per person-year (2022). Background: MEPS 2022 mean expenditure per person ($8,406 at 45-64, $13,524 at ≥65; linear between 54.5 and 75 y). 2025 values: MI $30,285, stroke $21,784, HF $17,924; post-MI and post-HF $2,437, post-stroke $19,889; CKD 3a $2,743, 3b $6,745, 4 $8,746; dialysis $107,240; background $7,859 at 50 y + $269.4 per year. SoC drug/monitoring cost $1,200 stays an assumption. The R2 values ("Published literature") are not kept as a scenario (author decision: unreferenced). HCUP values read from the brief's PDF (Internet Archive copy; the HCUP site did not respond).

---

## D-040: GLP-1 RA Commercial Price by Diabetes Status; Price Scenarios at Patient Level
**Date**: 2026-11-09  
**Decision**: Commercial GLP-1 RA price with type 2 diabetes = semaglutide net price × Ozempic/Wegovy list-price ratio (1,028/1,349; $5,205/y; `glp1_dm_price_ratio`, DSA 0.613 [Ozempic self-pay] to 1); $6,830 without diabetes. The ratio applies to semaglutide only (other GLP-1 agents: 1). SGLT2i keeps the brand NADAC price without rebate (gross vs net asymmetry stated; it works against SGLT2i). Repricing and threshold prices now use the patient-level base case (prices by drug, payer and diabetes status; `drug_prices()`, `set_prices()`, `reprice(ps, ...)`). Price scenarios add: $6,830 for all (R2 base); generic dapagliflozin with type 2 diabetes and brand without (generic labels: glycemic control and HF hospitalization risk reduction in type 2 diabetes with CVD or multiple CV risk factors; openFDA, 2026); generic for all; SGLT2i at a net price (semaglutide net-to-list ratio 0.422 × SGLT2i list $6,500).

---

## D-041: Third-Review Structural Scenarios (26 in All)
**Date**: 2026-11-09  
**Decision**: New or changed scenarios: add-on therapy in both directions (`addon_glp1`: GLP-1 RA added at 1 year in the SGLT2i arm with type 2 diabetes while on SGLT2i and not on dialysis when baseline UACR × (1 − 0.351) ≥ 100 mg/g; guideline UACR ≥100 mg/g on first-line therapy; DAPA-CKD UACR −35.1% with T2D; the model keeps UACR at baseline); SGLT2i and GLP-1 RA stopped at dialysis (`stop_glp1_at_kf`); dialysis starting at eGFR 10 (USRDS 2023 ADR mean 9.9; kidney failure still counted at 15; CKD 4 cost before dialysis; drugs stop at dialysis start); age-dependent decision not to start dialysis (Wong et al. CJASN 2016: 3.8% <45 y to 46.7% ≥85 y, linear; conservative care at the CKD 4 cost and decrement, drugs continue; one uniform draw per patient shared across arms and scenarios); GLP-1 RA FLOW effects only with type 2 diabetes (`glp1_flow_dm`, also in the combined scenario); trial-slope-matched kidney effects; R2 kidney calibration; PREVENT HbA1c model. The combined conservative scenario keeps its R2 components with the two-way add-on and FLOW in T2D only. Runs: 26 structural scenarios in 14 parts (7 jobs); DSA 53 parameters in 26 shards (shard 1 holds 3).

---

## D-042: Co-Primary Analysis With Trial-Slope-Matched Kidney Effects (Fourth Pre-Submission Review)
**Date**: 2026-11-15  
**Decision**: Two co-primary analyses. Analysis 1 (HR-derived, unchanged): kidney slope ratios from the meta-analysis event HRs (SGLT2i 0.63, GLP-1 RA 0.81). Analysis 2 (trial-slope-matched): ratios that reproduce the trial total eGFR slope differences at the trials' baseline eGFR and UACR, ratio = 1 − difference / model untreated decline (3.265 DAPA-CKD, 2.727 FLOW; `scripts/kidney_slope_check.R`): SGLT2i 0.709 (95% CI 0.611-0.807, from dapagliflozin vs placebo 0.95 [0.63-1.27], Heerspink et al. Lancet Diabetes Endocrinol 2021, abstract checked on PubMed 15 Nov 2026), GLP-1 RA 0.575 (0.461-0.685, from semaglutide vs placebo 1.16 [0.86-1.47], Perkovic et al. NEJM 2024; CI from secondary reports of the NEJM result, to check against NEJM Table 2). The CI gives the lognormal PSA SE and the DSA bounds (`MATCHED_KIDNEY`, `set_kidney_matched()` in R/01_parameters.R). Analysis 2 gets the base case with patient-level outputs (subgroups, thresholds, price scenarios), the 53-parameter DSA and the 500-iteration PSA (same seeds as analysis 1, so iterations are paired). Structural scenarios and agents stay built on analysis 1. Switch: `CKM_ANALYSIS=matched` (outputs to `outputs_matched/` locally; workflow input `analysis=matched`, artifact `ckm-results-<mode>-matched`, no scenario jobs).  
**Why**: the reviewer (C2, R4) showed that at trial baseline the HR-derived ratios imply 127% of the DAPA-CKD and 45% of the FLOW slope difference, so analysis 1 favors SGLT2i; he asked to consider the empirically anchored construction as co-primary. Author decision 15 Nov: co-primary with its own PSA and DSA.

---

## D-043: Full Incremental Analysis (Efficient Frontier)
**Date**: 2026-11-15  
**Decision**: Besides the three pairwise comparisons, every analysis reports the efficient frontier (`efficient_frontier()` in R/09_results.R; `outputs/tables/frontier_stage3.csv`): strongly dominated, then extendedly dominated strategies removed; frontier ICERs vs the next less costly frontier strategy. R3 results: base case GLP-1 RA dominated; combined conservative SGLT2i extendedly dominated (frontier GLP-1 RA vs SoC $56,700/QALY); trial-slope-matched GLP-1 RA extendedly dominated (frontier SGLT2i vs SoC $45,300/QALY); all other scenarios simple dominance of GLP-1 RA. Pairwise verdicts vs SoC are kept and described as applying where the other class is not an option.  
**Why**: reviewer C5 (R4): the combined-scenario ranking was reported without the extended-dominance check; CHEERS expects a full incremental analysis for three strategies.

---

## D-044: Tirzepatide Agent Inputs From the SURPASS-CVOT Indirect Comparison (R7)
**Date**: 2026-12-17  
**Decision**: Tirzepatide vs placebo, from the SURPASS-CVOT indirect comparison with the REWIND placebo arm (Sattar et al. Diabetes Care 2026;49(10):1771-1778, PMID 41940793), whole REWIND population, propensity-adjusted: 3P-MACE 0.75 (0.60-0.93), CV death 0.72 (0.53-0.98). The prespecified primary analysis (REWIND target population) gave 0.72 and 0.75; the whole-population analysis is used because two-thirds of REWIND had no prior CVD (closer to Stage 3) and it is more precise. HF hospitalization stays 0.67 (0.26-1.70, Sattar 2022 meta-analysis), consistent with Sattar 2026's CV death or HF composite (0.66-0.70); no HF-only estimate exists. Kidney: total eGFR slope ratios chained through REWIND, dulaglutide vs placebo 1.37/1.56 = 0.878 (Botros 2023, PMID 37343574) × tirzepatide vs dulaglutide 2.29/2.57 = 0.891 (SURPASS-CVOT, Zoungas et al. Lancet Diabetes Endocrinol 2026;14:544-557, PMID 42114520) = 0.78; range 0.58 (high-risk CKD slopes 1.79/2.72) to 0.84 (low-to-moderate risk 2.42/2.54). Replaces MACE 0.81 (indirect via Nicholls 2025), CV death 0.90 (Sattar 2022) and kidney 0.58 (SURPASS-4 vs insulin glargine, an albuminuria-driven composite).  
**Alternatives**: the prespecified primary analysis (less precise, a population further from Stage 3); the eGFR-based composite as a bound (it chains to 0.675, a larger benefit than the slope chain, so the high-risk CKD slope ratio is the lower bound instead).  
**Why**: The R7 co-author review (item 1) asked for the SURPASS-CVOT update. Only the sotagliflozin/tirzepatide agent run depends on these values.

---

## D-045: Dulaglutide Kidney Input as the REWIND Slope Ratio (R7)
**Date**: 2026-12-17  
**Decision**: Dulaglutide kidney slope ratio 0.85 (REWIND composite renal outcome, driven by new macroalbuminuria; D-033) → 0.878, the total eGFR slope ratio −1.37/−1.56 mL/min/1.73 m²/year (Botros et al. Diabetes Care 2023;46:1524-1530). Range 0.81-0.95: the slope difference 0.19 has P < 0.001, so its SE is at most 0.19/3.29 = 0.058 and the 95% CI at least as narrow as 0.08-0.30; ratio = 1 − difference/1.56. The full text with the published CI could not be reached (publisher bot check, 17 Dec 2026), so this conservative bound is used.  
**Why**: consistency with the tirzepatide input, which is chained through the same REWIND slopes (D-044); albuminuria-driven composites overstate kidney-function effects. Only the canagliflozin/dulaglutide run depends on it.

---

## D-046: Sotagliflozin Net Price (R7)
**Date**: 2026-12-17  
**Decision**: Sotagliflozin $4,800 → $5,208 per year ($434 per month net, Zhang et al. 2027, PMID 42815751), commercial and Medicare (no negotiated Medicare price); range $2,400-$7,500 kept.  
**Why**: R7 co-author review (item 2): a published net price replaces the assumption.

---

## D-047: Add-on Scenarios With Identical Triggers (R7)
**Date**: 2026-12-17  
**Decision**: Three structural scenarios (29 in all; 28 besides the trial-slope-matched analysis): (a) identical triggers in all arms — each active arm adds the other class at the first of 1 year with type 2 diabetes and persistent albuminuria on the first drug (baseline UACR × (1 − reduction) ≥ 100 mg/g; SGLT2i 35.1%, DAPA-CKD; GLP-1 RA 34%, FLOW participants not on SGLT2i, Mann et al. Nat Med 2024, PMID 38914124), the first HF hospitalization, or CKD stage 4; SoC adds an SGLT2i at HF hospitalization or CKD stage 4; (b) the 1-year albuminuria trigger only, SoC without add-on; (c) the HF hospitalization or CKD stage 4 trigger only, SoC adding an SGLT2i as in (a) (author decision, 17 Dec), so (a) vs (c) isolates the albuminuria trigger. A GLP-1 RA added without diabetes gets class effects and the non-diabetes price; it is not started on dialysis; an SGLT2i is not started at kidney failure. Combined conservative now uses add-on (a) (author decision, 17 Dec); the one-way add-on scenario (D-041) stays. New parameters `addon_glp1_events`, `addon_sglt2i_uacr`, `glp1_uacr_reduction`, off by default and outside DSA/PSA, so base case, DSA and PSA are unchanged (checked: pilot base case and 27 unchanged scenarios identical to the byte with the old code). Workflow: 29 structural scenarios in 16 parts; `task=targeted` runs base case, agents, the 4 new or changed scenarios (`run_scenarios.R 3 r7`) and the pathway runs.  
**Why**: R7 co-author review (item 5) and Limitation 2 (add-on triggers differed between arms).

---

## D-048: Pathway Decomposition by Shapley Values (R7)
**Date**: 2026-12-17  
**Decision**: The base-case increments (costs, QALYs, INMB; analysis 1, HR-derived) are split over the 4 treatment-effect pathways (MACE, HF hospitalization, CV death, kidney slope), each switched off in both classes at once, by Shapley values over all 16 on/off combinations (`run_scenarios.R 3 pathways`, `scripts/pathway_decomposition.R`, `outputs/tables/pathways_stage3.csv`); the all-off run gives the drug cost with no treatment effect as its own row. The decomposition is exact (sum = total) and order-free. The model has no other treatment effects (risk factors drift equally in all arms; utility gain is a scenario only), so the 4 pathways are complete. The all-on run reproduces the base case; the runs with kidney or CV-death effects off reproduce the stored scenarios (checked in the pilot).  
**Alternatives**: one-at-a-time removal (depends on order, does not sum to the total).  
**Why**: R7 co-author review (item 4).

---

## D-049: Phenotype Subgroups With Monte Carlo SE (R7)
**Date**: 2026-12-17  
**Decision**: New subgroup dimension "Phenotype" in `subgroup_table()`: type 2 diabetes without CKD (metabolic-predominant; CKD = eGFR < 60 or UACR ≥ 30; 680 of 20,000), CKD without diabetes (5,745), both (13,315), neither (260). Every subgroup row now carries Monte Carlo SEs from per-patient paired differences (SD/√n), as in the base-case Monte Carlo error. Computed from the stored base case without a rerun (existing rows reproduced to 1e-9).  
**Alternatives**: a separately simulated metabolic-predominant cohort (more time; not chosen by the authors).  
**Why**: R7 co-author review (item 3).
