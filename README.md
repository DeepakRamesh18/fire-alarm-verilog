# Fire Alarm Controller (Verilog)

A fire alarm controller built in Verilog HDL. It filters out false alarms, latches a real
alarm until an authorized reset, lets the siren be silenced temporarily, and counts how many
alarms have happened. This is a work in progress: version 2 of a planned six.

## Features

- **False-alarm filter.** The smoke sensor has to read 1 for several ticks in a row before it
  is believed, so a short blip (steam, dust, noise) never sounds the alarm. A reading of 0 in
  the middle restarts the count.
- **Latched alarm.** Once the alarm starts, it stays on even if the smoke clears, because
  someone has to confirm that it is safe.
- **Safe reset.** The reset button works only when the smoke is gone. Pressing it while smoke
  is still present does nothing.
- **Temporary silence.** A silence button mutes the siren for a set time. The alarm is not
  cleared, so the siren sounds again when the delay ends unless the alarm was reset.
- **Alarm counter.** Counts real alarms (one per alarm, not one per tick, and a re-sound
  after a silence is not counted as a new alarm). It stops at its maximum instead of wrapping.

## Design

The false-alarm filter is a separate counter block, so the main FSM stays small:

| State | Siren | Moves on when |
|---|---|---|
| `IDLE` | off | the filter confirms smoke, then goes to `ALARM` |
| `ALARM` | on | silence pressed (to `SILENCED`), or smoke gone and reset pressed (to `IDLE`) |
| `SILENCED` | off | the silence timer ends (to `ALARM`), or smoke gone and reset pressed (to `IDLE`) |

## Design evolution

| Version | Addition |
|---|---|
| 1 | One zone: smoke filter, latched alarm, reset only when the smoke has cleared |
| 2 | Silence button with a re-sound timer, and an alarm event counter |

Planned next: several zones (arrays and loops), whole-building status, escalation, and edge
cases such as a stuck sensor.

## Files

- `fire_alarm.v` - the controller module
- `fire_alarm_tb.v` - a self-checking testbench

## Simulation

Requires [Icarus Verilog](https://github.com/steveicarus/iverilog).

```bash
iverilog -o sim fire_alarm.v fire_alarm_tb.v
vvp sim
```

The testbench prints a PASS or FAIL line for each check and `ALL TESTS PASSED` at the end.

## What was verified

- A short blip and a streak that keeps breaking do not sound the alarm
- Steady smoke sounds the alarm, and the siren stays on after the smoke clears
- Reset is ignored while smoke is present, and works once the smoke has cleared
- A silence mutes the siren and it re-sounds after the delay
- A silence after an interrupted silence lasts the same time (the timer clears properly)
- The alarm counter counts one per alarm, and re-sounds are not counted

## Known limitations

- Only one zone so far.
- The reset has no authorization check beyond the button itself.
- The silence and filter times are placeholder parameters, in clock ticks.

## Note

This was an individual project. I used AI tools (Claude) to help me with errors, Verilog
syntax, debugging, assembling the module, and writing the testbench. The design decisions
(a separate smoke filter, the latched alarm, the rule that reset only works once the smoke is
gone, and the silence behavior) were worked out by me version by version.
