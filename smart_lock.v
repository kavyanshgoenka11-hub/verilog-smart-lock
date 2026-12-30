`timescale 1ms/1us
// Smart lock FSM with decoy-PIN honeytrap.
// Keys: 0-9 digits, KEY_CHANGE (*) change PIN, KEY_CLEAR (#) clear entry.
// key_valid must be a one-clock pulse per key press (already debounced).
module smart_lock #(
    parameter [15:0] DEFAULT_PIN    = 16'h1234,
    parameter [15:0] DECOY_PIN      = 16'h2345,
    parameter        UNLOCK_CYCLES  = 5000,   // 5 s with a 1 kHz clock
    parameter        LOCKOUT_CYCLES = 30000   // 30 s with a 1 kHz clock
) (
    input  wire       clk,
    input  wire       rst_n,        // asynchronous, active low
    input  wire       key_valid,
    input  wire [3:0] key,
    output wire       unlock,       // drives the servo/latch
    output wire       granted,      // "ACCESS GRANTED" message
    output wire       alarm,        // buzzer
    output wire       locked_out,
    output reg  [2:0] digit_count   // number of '*' to show (masked entry)
);
    localparam [3:0] KEY_CHANGE = 4'hA, KEY_CLEAR = 4'hB;
    localparam [2:0] S_ENTER = 3'd0, S_CHECK = 3'd1, S_OPEN = 3'd2,
                     S_TRAP  = 3'd3, S_LOCK  = 3'd4, S_NEW  = 3'd5;

    reg [2:0]  state;
    reg [15:0] pin, entry;
    reg        change_req;
    reg        failed_once;
    reg [31:0] timer;

    assign unlock     = (state == S_OPEN);
    assign granted    = (state == S_OPEN) || (state == S_TRAP);
    assign alarm      = (state == S_TRAP) || (state == S_LOCK);
    assign locked_out = (state == S_LOCK);

    wire is_digit = key_valid && (key <= 4'd9);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_ENTER; pin <= DEFAULT_PIN; entry <= 16'h0;
            digit_count <= 0; change_req <= 0; failed_once <= 0; timer <= 0;
        end else begin
            case (state)
                S_ENTER: begin
                    if (is_digit) begin
                        entry <= {entry[11:0], key};
                        digit_count <= digit_count + 1'b1;
                        if (digit_count == 3'd3) state <= S_CHECK;
                    end else if (key_valid && key == KEY_CLEAR) begin
                        digit_count <= 0; change_req <= 0;
                    end else if (key_valid && key == KEY_CHANGE) begin
                        digit_count <= 0; change_req <= 1;
                    end
                end
                S_CHECK: begin
                    digit_count <= 0;
                    change_req  <= 0;
                    if (entry == pin) begin
                        failed_once <= 0;
                        timer <= UNLOCK_CYCLES - 1;
                        state <= change_req ? S_NEW : S_OPEN;
                    end else if (entry == DECOY_PIN) begin
                        timer <= UNLOCK_CYCLES - 1;
                        state <= S_TRAP;
                    end else if (failed_once) begin
                        failed_once <= 0;
                        timer <= LOCKOUT_CYCLES - 1;
                        state <= S_LOCK;
                    end else begin
                        failed_once <= 1;
                        state <= S_ENTER;
                    end
                end
                S_OPEN, S_TRAP, S_LOCK: begin   // timed states ignore keys
                    if (timer == 0) state <= S_ENTER;
                    else timer <= timer - 1'b1;
                end
                S_NEW: begin
                    if (is_digit) begin
                        entry <= {entry[11:0], key};
                        if (digit_count == 3'd3) begin
                            // the new PIN must not equal the decoy
                            if ({entry[11:0], key} != DECOY_PIN) pin <= {entry[11:0], key};
                            digit_count <= 0;
                            state <= S_ENTER;
                        end else digit_count <= digit_count + 1'b1;
                    end else if (key_valid && key == KEY_CLEAR) begin
                        digit_count <= 0; state <= S_ENTER;
                    end
                end
                default: state <= S_ENTER;
            endcase
        end
    end
endmodule
