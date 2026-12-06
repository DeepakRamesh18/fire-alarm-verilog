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

## Why the code is written this way

Each block in the code has a comment banner with `WHAT` (what the block does) and `WHY` (the
reason it is written that way, usually a bug it avoids). The main ones, so they are easy to
remember when you open the code again:

- **The smoke filter is its own counter, separate from the FSM.** The filter deals with noise
  and the FSM deals with the alarm, so the FSM stays small. A reading of 0 restarts the streak,
  and the count stops at `SMOKE_TICKS` so it cannot wrap around during a long fire.
- **`ALARM` is latched.** It leaves only when the smoke is gone AND the reset button is pressed.
  Someone has to confirm it is safe, and a reset while smoke is still present does nothing.
- **The silence timer is tied to the state, not to the button.** `silence_btn` is a brief press
  that is high for one tick only, so the delay has to be measured by time spent in `SILENCED`.
- **The silence timer is cleared whenever the state is not `SILENCED`.** If someone resets while
  silenced, a leftover count would make the next silence shorter than it should be.
- **The alarm counter counts on `state == IDLE && next_state == ALARM`.** That is true for
  exactly one tick per alarm. Counting every tick in `ALARM` would add 100 for a 100-tick alarm.
  A re-sound after a silence goes `SILENCED` to `ALARM`, so it is not counted as a new alarm.
- **The alarm counter saturates at `8'hFF`.** It stops instead of wrapping to 0, so an old count
  can never quietly look like a new one.
- **`siren` defaults to 0 at the top of the output block.** Only `ALARM` sets it to 1.

## Note

This was an individual project. I used AI tools (Claude) to help me with errors, Verilog
syntax, debugging, assembling the module, and writing the testbench. The design decisions
(a separate smoke filter, the latched alarm, the rule that reset only works once the smoke is
gone, and the silence behavior) were worked out by me version by version.
