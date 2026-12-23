# EV Charging Load Impact and Smart Charging on an 11 kV/415 V Distribution Feeder

A 24-hour steady-state study of how residential EV charging affects a 500 kVA radial distribution feeder, and how much coordinated (smart) charging reduces that impact. Built in MATLAB/Simulink (Simscape Electrical, Phasor mode).

![100% EV penetration, 7.4 kW chargers](stress_100pct.png)

*Hour 1 = 00:00-01:00. Black dashed line = no EVs.*

## Key findings

With 7.4 kW home chargers at **100% EV adoption**:

| Strategy | Lowest bus voltage (pu) | Peak transformer loading | Daily losses | EV-induced losses |
|---|---|---|---|---|
| No EVs | 0.9622 | 45.5% | 71.1 kWh | - |
| Uncoordinated | **0.9293 (below 0.94 limit)** | 95.4% | 118.0 kWh | 46.9 kWh |
| Off-peak start (23:00-03:00) | 0.9509 | 70.6% | 104.9 kWh | 33.8 kWh |
| Valley-filling | 0.9622 | 45.5% | 97.9 kWh | 26.8 kWh |

- Uncoordinated charging violates the voltage limit for about two hours in the evening (about 18:00-20:00) and drives the transformer to 95% of its rating.
- Simple off-peak shifting creates a new overnight peak (rebound peak), loading the transformer to 70.6%.
- Valley-filling keeps peak loading and voltage at the no-EV values and cuts EV-induced losses by about 43%.

### All scenarios

**7.4 kW chargers, 12 kWh per EV per day**

| EV penetration | Strategy | Vmin (pu) | Peak Tx loading (%) | Losses (kWh/day) |
|---|---|---|---|---|
| 0% | No EVs | 0.9622 | 45.5 | 71.1 |
| 29% | Uncoordinated | 0.9521 | 59.4 | 81.8 |
| 29% | Off-peak | 0.9622 | 45.5 | 77.0 |
| 29% | Valley-filling | 0.9622 | 45.5 | 76.5 |
| 57% | Uncoordinated | 0.9450 | 72.2 | 94.3 |
| 57% | Off-peak | 0.9622 | 47.7 | 85.8 |
| 57% | Valley-filling | 0.9622 | 45.5 | 84.0 |
| 100% | Uncoordinated | 0.9293 | 95.4 | 118.0 |
| 100% | Off-peak | 0.9509 | 70.6 | 104.9 |
| 100% | Valley-filling | 0.9622 | 45.5 | 97.9 |

**3.3 kW chargers, 9 kWh per EV per day**

| EV penetration | Strategy | Vmin (pu) | Peak Tx loading (%) | Losses (kWh/day) |
|---|---|---|---|---|
| 21% | Uncoordinated | 0.9578 | 52.1 | 76.6 |
| 21% | Off-peak | 0.9622 | 45.5 | 73.9 |
| 21% | Valley-filling | 0.9622 | 45.5 | 73.9 |
| 43% | Uncoordinated | 0.9534 | 57.8 | 82.7 |
| 43% | Off-peak | 0.9622 | 45.5 | 77.7 |
| 43% | Valley-filling | 0.9622 | 45.5 | 77.4 |
| 57% | Uncoordinated | 0.9511 | 63.0 | 87.4 |
| 57% | Off-peak | 0.9622 | 45.5 | 80.6 |
| 57% | Valley-filling | 0.9622 | 45.5 | 80.1 |

With the smaller 3.3 kW chargers, no voltage or transformer limit is violated even at 57% penetration; the impact shows up as higher peak loading and losses.

In every scenario the three strategies deliver the same total EV energy, so the comparison is like-for-like.

## Network model

- Source: 11 kV, 50 Hz grid equivalent
- Transformer: 500 kVA, 11 kV/415 V, Dyn, about 4.5% impedance
- Feeder: six 30 m PI-section cable segments (185 mm2 aluminium-type parameters), one load bus after each
- Loads: 14 houses per bus (84 total), 2.5 kW per house at peak, 0.9 power factor, constant-impedance model
- Measurements: bus voltages at all six buses and V/I on the 11 kV side
- Simulation: Phasor mode, one steady-state solve per hour for 24 hours

## Charging strategies

1. **Uncoordinated:** EVs plug in on arrival (normally distributed around 18:30) and charge immediately at full power.
2. **Off-peak:** every EV starts at a random time between 23:00 and 03:00.
3. **Valley-filling:** a central controller fills the lowest-load hours (water-filling) subject to a per-hour power cap, assuming all EVs are plugged in from 18:00 to 07:00.

## Limits used

- Bus voltage at or above 0.94 pu (-6%)
- Transformer loading at or below 100% of 500 kVA

## Assumptions and limitations

- Loads are modelled as constant impedance, which draws slightly less power at low voltage than constant-power loads; this makes the uncoordinated impact look slightly milder than reality.
- Phasor (steady-state) analysis only: no harmonics, no transients.
- Valley-filling is an idealised central controller and is a best-case bound, not a deployable scheme.
- Arrival times, EV energy needs and the base load profile are assumed values, not measured data.
- Penetration is rounded to a whole number of EVs per bus.

## Files

- `ev_feeder.slx` - Simulink feeder model
- `ev_study.m` - runs the 24-hour study for all scenarios and prints the summary table and plots
- `ev_results_3p3kW.mat`, `ev_results_7p4kW.mat` - saved results (struct array `R`)
- `stress_100pct.png` - 100% penetration plot

## How to run

1. Put `ev_feeder.slx` and `ev_study.m` in the same folder and open MATLAB there (Simulink and Simscape Electrical required).
2. In the settings block at the top of `ev_study.m`, set the charger power, daily energy and penetration list.
3. Run `ev_study`. Each full run takes about 9 minutes.

Tested with MATLAB R2024b.
