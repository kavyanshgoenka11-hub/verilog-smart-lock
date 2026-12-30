# Verilog Smart Lock with Honeytrap

A finite state machine version of my Arduino PIN lock.
Verified in simulation only; not synthesized or run on hardware.

## Features
- 4-digit PIN with digit count for masked display
- Decoy PIN: shows "granted", stays locked, raises an alarm
- Lockout after two consecutive wrong PINs
- PIN change only after entering the current PIN

## State diagram
```mermaid
stateDiagram-v2
    [*] --> ENTER
    ENTER --> CHECK: 4th digit
    CHECK --> OPEN: PIN matches
    CHECK --> NEW: PIN matches, change requested
    CHECK --> TRAP: decoy PIN
    CHECK --> LOCK: second wrong PIN
    CHECK --> ENTER: first wrong PIN
    OPEN --> ENTER: timer done
    TRAP --> ENTER: timer done
    LOCK --> ENTER: timer done
    NEW --> ENTER: 4 digits or clear
```

## Simulation results
![Test log](log.png)
![Waveform](waveform.png)

## Run
```
iverilog -g2012 -o sim smart_lock.v tb_smart_lock.v
vvp sim
```
