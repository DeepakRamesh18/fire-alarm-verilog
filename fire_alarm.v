module fire_alarm(
    input  clk,
    input  rst,

    input  smoke_sensor,   // 1 while the sensor detects smoke (can blip for a tick or two)
    input  rst_btn,        // 1 while the authorized reset button is pressed
    input  silence_btn,    // 1 for a brief press: temporarily mute the siren

    output reg       siren,        // 1 while the alarm is sounding
    output reg [7:0] alarm_count   // how many real alarms have started since power-up
);

    // =========================================================
    // PARAMETERS AND STATES
    //
    // SMOKE_TICKS:  how many ticks in a row the sensor must read 1 before
    //               we believe it (so a short blip never reaches the alarm).
    // SILENCE_TIME: how long a silenced alarm stays quiet before it re-sounds.
    // =========================================================

    parameter SMOKE_TICKS  = 3;
    parameter SILENCE_TIME = 5;

    parameter IDLE     = 2'd0,
              ALARM    = 2'd1,
              SILENCED = 2'd2;

    reg [1:0] state, next_state;


    // =========================================================
    // SMOKE FILTER
    //
    // WHAT: counts how many ticks IN A ROW the sensor has read 1, and says
    //      "smoke_confirmed" once that reaches SMOKE_TICKS.
    //   sensor reads 0         -> the streak is broken, start over
    //   sensor 1, below limit  -> count one more tick
    //   at the limit           -> hold, so it cannot wrap around in a long fire
    // WHY SEPARATE FROM THE FSM: the filter deals with noise, the FSM with
    //      the alarm, so the FSM stays small.
    // =========================================================

    reg [7:0] smoke_count;
    wire      smoke_confirmed;

    always @(posedge clk or posedge rst) begin
        if (rst)
            smoke_count <= 0;
        else if (smoke_sensor == 0)
            smoke_count <= 0;
        else if (smoke_count < SMOKE_TICKS)
            smoke_count <= smoke_count + 1;
    end

    assign smoke_confirmed = (smoke_count == SMOKE_TICKS);


    // =========================================================
    // STATE REGISTER
    // =========================================================

    always @(posedge clk or posedge rst) begin
        if (rst)
            state <= IDLE;
        else
            state <= next_state;
    end


    // =========================================================
    // SILENCE TIMER
    //
    // WHAT: counts how long we have been in SILENCED.
    // WHY TIED TO THE STATE, NOT THE BUTTON: silence_btn is a brief press, so
    //      it is high for one tick only; the delay must be measured by time
    //      spent in SILENCED.
    // WHY CLEARED OUTSIDE SILENCED: if someone resets while silenced, the
    //      timer must not keep its old value, or the NEXT silence would be
    //      shorter than it should be.
    // =========================================================

    reg [7:0] silence_timer;

    always @(posedge clk or posedge rst) begin
        if (rst)
            silence_timer <= 0;
        else if (state != SILENCED)
            silence_timer <= 0;
        else if (silence_timer == SILENCE_TIME - 1)
            silence_timer <= 0;
        else
            silence_timer <= silence_timer + 1;
    end


    // =========================================================
    // NEXT STATE LOGIC
    //
    // IDLE     waits for confirmed smoke.
    // ALARM    is LATCHED. It leaves only when the smoke is gone AND the reset
    //          button is pressed (a reset while smoke is still present does
    //          nothing), or to SILENCED when the silence button is pressed.
    // SILENCED mutes the siren temporarily. When the delay runs out it goes
    //          back to ALARM (the alarm was never cleared, only muted). It can
    //          also be reset the same way as ALARM.
    // =========================================================

    always @(*) begin

        next_state = state;

        case (state)

            IDLE: begin
                if (smoke_confirmed == 1)
                    next_state = ALARM;
                else
                    next_state = IDLE;
            end

            ALARM: begin
                if (smoke_sensor == 0 && rst_btn == 1)
                    next_state = IDLE;
                else if (silence_btn == 1)
                    next_state = SILENCED;
                else
                    next_state = ALARM;
            end

            SILENCED: begin
                if (silence_timer == SILENCE_TIME - 1)
                    next_state = ALARM;
                else if (smoke_sensor == 0 && rst_btn == 1)
                    next_state = IDLE;
                else
                    next_state = SILENCED;
            end

            default: next_state = IDLE;

        endcase

    end


    // =========================================================
    // ALARM COUNTER (event counter)
    //
    // WHAT: how many real alarms have started since power-up.
    // WHY state == IDLE && next_state == ALARM: that is true for exactly ONE
    //      tick per alarm (the moment it starts). Counting every tick spent in
    //      ALARM would add 100 for a 100-tick alarm. Re-sounding after a
    //      silence goes SILENCED -> ALARM, so it is not counted as a new event.
    // SATURATES: it stops at its maximum instead of wrapping to 0, so an old
    //      count can never quietly look like a new one.
    // =========================================================

    always @(posedge clk or posedge rst) begin
        if (rst)
            alarm_count <= 0;
        else if (state == IDLE && next_state == ALARM && alarm_count != 8'hFF)
            alarm_count <= alarm_count + 1;
    end


    // =========================================================
    // OUTPUT LOGIC
    // =========================================================

    always @(*) begin

        siren = 0;

        case (state)
            ALARM: siren = 1;
        endcase

    end

endmodule
