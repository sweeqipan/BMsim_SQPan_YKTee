# BMsim Challenge Simulation Submission

This repository contains MATLAB simulation code and generated results for the
BMsim Bloch-McConnell simulation challenge:

https://github.com/pulseq-cest/BMsim_challenge

## Contents

- `code/BMsim_Run_All_Complete.m`  
  Complete MATLAB runner for BMsim challenge cases 1-8.
- `results/BMsim_Complete_Results.xlsx`  
  Excel workbook containing raw z-spectra, M0-normalized z-spectra, MTRasym,
  offsets, run summary, and participant comparison metrics.
- `results/*.png`  
  Exported figures for z-spectrum and MTRasym inspection.
- `results/*.fig`  
  MATLAB figure files for interactive inspection.
- `docs/submission_overview.md`  
  Suggested overview-sheet entries for the BMsim participant spreadsheet.

## Method Summary

The simulation uses a MATLAB implementation of a dynamic n-pool
Bloch-McConnell model. Pool parameters are read from the official BMsim YAML
case files, and RF pulse shapes are read from the official challenge CSV files
where applicable.

The solver propagates the full x, y, and z magnetization components for each
pool. Each frequency offset is solved by matrix exponential propagation using
MATLAB `expm`; the affine relaxation recovery term is handled with `A\B`
instead of adding a homogeneous matrix dimension.

The reported z-spectrum values are raw simulated values, including the exact
decimal value at the `-300 ppm` M0 point. A separate Excel sheet also stores
the M0-normalized spectrum for reference.

MTRasym is calculated as:

```text
MTRasym(offset) = Z(-offset) - Z(+offset)
```

## Reproducing The Results

1. Download or clone the official BMsim challenge repository.
2. Put `code/BMsim_Run_All_Complete.m` in the folder that contains
   `case_1`, `case_2`, ..., `case_8`.
3. If participant comparison is desired, place the public participant workbook
   at:

```text
../../BMsim_challenge_official/BMsim_official_participant_results.xlsx
```

4. Run the script in MATLAB:

```matlab
BMsim_Run_All_Complete
```

The script writes Excel and figure outputs into the same folder as the script.

## Generated Outputs

The included results were generated with MATLAB R2025b on 2026-05-15.

