# Spreadsheet Overview Entries

Suggested entries for the BMsim challenge spreadsheet overview:

| Field | Entry |
| --- | --- |
| prog. language | MATLAB R2025b |
| number of pools | dynamic, read from YAML; 2-pool or 5-pool depending on case |
| MT component(s) | x, y, z full 3-component magnetization for every pool |
| MT lineshape | Lorentzian via full Bloch-McConnell equations and finite T2; no super-Lorentzian approximation |
| f_water = 1 ? | yes |
| Solver (expm? integrator) | matrix exponential, MATLAB expm; affine recovery term handled with A\B |
| Homogeneous matrix? (additional dimension for inhomogeneous term) | no |

Short method description:

```text
MATLAB implementation of a dynamic n-pool Bloch-McConnell simulator. Pool
parameters are read from the BMsim YAML files, and RF waveforms are read from
the challenge RF CSV files when applicable. The solver uses the full x/y/z
magnetization components for all pools and propagates each offset with MATLAB
matrix exponential expm. The inhomogeneous relaxation recovery term is handled
analytically using A\B rather than augmenting the system with an additional
homogeneous dimension. Results are reported as raw z-spectrum values including
the exact -300 ppm M0 point, with MTRasym computed as
Z(-offset) - Z(+offset).
```

