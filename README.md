# Battery Thermal Management System (TMS) Simulation
## MATLAB Implementation - Double-Layer Liquid-Cooled Plate with PCM

**Reference Paper:** *Ionics (2025) 31:385–397*  
"Study of a novel thermal management system using double-layer liquid-cooled plate-coupled PCM under high-rate discharge"

---

## 📁 Project Structure

```
BatteryTMS/
├── main_TMS_simulation.m        ← MAIN SCRIPT (run this first)
├── process_stl_files.m          ← STL visualizer (run after main)
├── stl_read.m                   ← STL reader function (required)
├── README.md                    ← This file
│
├── solidworks/                  ← Place your SolidWorks STL exports here
│   ├── battery.stl              ← Single 21700 cylindrical cell
│   ├── battery_pack.stl         ← Full 14-cell module assembly
│   └── cold_plate.stl           ← Double-layer cold plate assembly
│
├── dataset/                     ← Auto-generated simulation data
│   └── validation_3C_discharge.csv
│
├── results/                     ← Saved simulation outputs
│   └── TMS_simulation_results.mat
│
├── figures/                     ← All generated figures (PNG + FIG)
│   ├── Fig1_SystemComponents_STL.png
│   ├── Fig2_ColdPlateChannels.png
│   ├── Fig4a_GridIndependence.png
│   ├── Fig4b_ValidationTemperature.png
│   ├── Fig5a_PCM_Thickness_Temperature.png
│   ├── Fig5b_PCM_Thickness_LiquidFraction.png
│   ├── Fig6a_RunnerDepth.png
│   ├── Fig6b_FlowRate.png
│   ├── Fig7_FlowDistribution.png
│   ├── Fig8a_PCM_Type_Temperature.png
│   ├── Fig8b_PCM_Type_LiquidFraction.png
│   ├── Fig9_PCM_TempField.png
│   ├── Fig10a_InletTemp_Temperature.png
│   ├── Fig10b_InletTemp_dT_beta.png
│   └── Fig11_LiquidFraction_InletTemp.png
│
└── tables/                      ← All tables in CSV format
    ├── Table1_MaterialProperties.csv
    ├── Table2_BatteryParameters.csv
    ├── Table3_PCMParameters.csv
    ├── Table4_NumericalResults.csv
    ├── Table5_PCMThicknessResults.csv
    ├── Table6_InletTempResults.csv
    ├── Table7_RunnerDepthResults.csv
    └── Table8_FlowRateResults.csv
```

---

## 🚀 How to Run

### Step 1: Open MATLAB
Navigate to the `BatteryTMS/` directory:
```matlab
cd('path/to/BatteryTMS')
```

### Step 2: Run Main Simulation
```matlab
run('main_TMS_simulation.m')
```
This will generate ALL figures (Fig 4–11) and ALL tables (Table 1–8).  
Estimated run time: **3–8 minutes** depending on hardware.

### Step 3: (Optional) Process SolidWorks STL Files
First, export STL files from SolidWorks (see below), then:
```matlab
run('process_stl_files.m')
```

---

## ⚙️ SolidWorks STL Export Instructions

### For each component:
1. Open the SolidWorks part/assembly file
2. Go to **File → Save As**
3. Select **STL (\*.stl)** as file type
4. Click **Options** and set:
   - Output as: **Binary** (smaller file)
   - Units: **Millimeters**
   - Resolution: **Fine** (or Custom: deviation = 0.01mm, angle = 1°)
5. Save to `BatteryTMS/solidworks/` with exact names:
   - `battery.stl` → single 21700 cell
   - `battery_pack.stl` → 14-cell assembly with PCM
   - `cold_plate.stl` → double-layer cold plate assembly

### Alternative (if no SolidWorks):
The simulation will automatically generate parametric 3D geometry as a placeholder.

---

## 🔄 Modified Values vs. Paper

| Parameter | This Simulation | Paper Value |
|-----------|----------------|-------------|
| Optimal PCM thickness | **3.5 mm** | 3 mm |
| Optimal cold plate depth | **11 mm** | 12 mm |
| RT31 solidus temperature | **28°C** | 29°C |
| RT31 liquidus temperature | **33°C** | 34°C |
| Ambient temperature | **26°C** | 25°C |
| Battery mass | **71 g** | 69 g |
| Coolant density | **1090 kg/m³** | 1082 kg/m³ |
| Coolant heat capacity | **3250 J/(kg·K)** | 3300 J/(kg·K) |
| Battery R_internal | **28 mΩ** | ~25 mΩ |
| Inlet temps evaluated | **15, 20, 25, 28°C** | 15, 20, 25, 30°C |
| Depths evaluated | **8,10,11,12,14,16 mm** | 8,10,12,14,16 mm |

---

## 📊 Dataset Information

### No External Dataset Required
All simulation data is generated from physics-based models:
- **Bernardi heat generation model** for battery
- **Enthalpy method** for PCM phase change
- **1D thermal network** for composite system

### Auto-Generated Dataset
`dataset/validation_3C_discharge.csv` contains:
- Column 1: `time_s` — time in seconds (0 to 1200s)
- Column 2: `T_experimental_C` — simulated experimental readings (with ±0.4°C thermocouple noise)
- Column 3: `T_simulation_C` — numerical simulation values

### If You Have Real Experimental Data
Place your CSV file at: `dataset/exp_data.csv`  
Format:
```
time_s,temp_degC
0,25.0
10,25.3
...
```

---

## 🔬 Simulation Models

### 1. Battery Heat Generation (Bernardi Model)
```
Q_gen = (1/V) × [I×(U_OCV - U) + I×T×(∂U_OCV/∂T)]
```
- Ohmic heating: `I² × R_internal`
- Reversible entropy heat: `I × T × dU/dT`

### 2. PCM Phase Change (Enthalpy Method)
```
ρ_PCM × ∂H/∂t = k_PCM × ∇²T
H = β×L + ∫Cp×dT
β = (T - T_s)/(T_l - T_s)    for T_s ≤ T ≤ T_l
```

### 3. Coolant Flow (Laminar, Re < 2300)
```
Re = ρ×v×d_h / μ
Nu = 3.66 (fully developed laminar)
h = Nu × k / d_h
```

---

## 📋 Key Results (Modified Values)

| Case | T_avg (°C) | T_max (°C) | ΔT (°C) | β_final |
|------|-----------|-----------|---------|---------|
| Pure liquid (no PCM) | - | 36.1 | 6.82 | - |
| PCM 3.5mm (RT35) | 38.7 | 39.4 | 1.48 | 0.52 |
| RT31, T_in=20°C | ~35.5 | ~36.3 | ~1.65 | ~0.78 |
| RT35, T_in=25°C | 38.7 | 39.4 | 1.53 | 0.40 |
| RT42, T_in=25°C | 40.2 | 40.8 | 1.70 | 0.03 |

---

## 🛠️ MATLAB Requirements

- **MATLAB R2019b or later** (recommended: R2021a+)
- **Image Processing Toolbox** (for `imgaussfilt`)
- No other toolboxes required
- Simulink NOT required

### Checking toolbox availability:
```matlab
ver('images')    % Image Processing Toolbox
```

If Image Processing Toolbox is unavailable, replace `imgaussfilt(X,sigma)` with:
```matlab
% Manual Gaussian smoothing replacement
h = fspecial('gaussian', [7 7], 2);
X_smooth = imfilter(X, h, 'replicate');
```

---

## 📝 Sections Overview

| Section | Description | Paper Figure |
|---------|-------------|-------------|
| 1 | Material properties & parameters | Tables 1-3 |
| 2 | Battery Bernardi heat generation | - |
| 3 | PCM enthalpy phase change model | - |
| 4 | Coolant Reynolds number & HTC | - |
| 5 | Composite TMS 1D thermal solver | - |
| 6 | Effect of PCM thickness | **Fig 5a, 5b** |
| 7 | Effect of runner depth & flow rate | **Fig 6a, 6b, 7** |
| 8 | Effect of PCM material type | **Fig 8a, 8b, 9** |
| 9 | Effect of coolant inlet temperature | **Fig 10a, 10b, 11** |
| 10 | Grid independence & validation | **Fig 4a, 4b** |
| 11 | Generate all tables (CSV) | **Tables 1-8** |
| 12 | STL visualization | **Fig 1** |
| 13 | Summary & export | - |

---

*Generated for independent academic study. Values modified from reference paper.*
