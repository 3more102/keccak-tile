`timescale 1ns / 1ps

module keccak_core_tb;
  reg clk = 0;
  always #5 clk = !clk;
  reg rst_n = 0, load = 0, start = 0;
  reg [1599:0] state_in_flat = 0;
  wire [1599:0] state_out_flat;
  wire busy, done;
  reg [1599:0] expected [0:49];
  string vector_file;

  keccak_core dut (.*);

  task automatic tick;
    @(posedge clk);
    #1;
    @(negedge clk);
  endtask

  task automatic launch;
    start = 1;
    tick();
    start = 0;
    if ({busy, done} !== 2'b10)
      $fatal(1, "one-cycle start after !busy was dropped");
  endtask

  task automatic check_rounds(input integer base);
    for (integer round = 1; round <= 24; round++) begin
      tick();
      if (state_out_flat !== expected[base+round])
        $fatal(1, "XKCP state mismatch example offset=%0d round=%0d", base, round);
      if ({busy, done} !== (round == 24 ? 2'b01 : 2'b10))
        $fatal(1, "bad busy/done example offset=%0d round=%0d", base, round);
    end
  endtask

  initial begin
    if (!$value$plusargs("vectors=%s", vector_file))
      $fatal(1, "expected +vectors=<packed XKCP vectors>");
    $readmemh(vector_file, expected);
    @(negedge clk);
    rst_n = 1;

    // Consecutive reference permutations: the second input is the first
    // output, so it needs only START, not another load.
    load = 1;
    state_in_flat = expected[0];
    tick();
    load = 0;
    launch();
    check_rounds(0);
    if (state_out_flat !== expected[25])
      $fatal(1, "reference examples are not chained");
    if ($test$plusargs("load_first")) begin
      load = 1;
      tick();
      load = 0;
      if ({busy, done} !== 2'b00 || state_out_flat !== expected[0])
        $fatal(1, "one-cycle load after !busy was dropped");
      $display("PASS: standalone immediate LOAD control");
      $finish;
    end
    launch();
    check_rounds(25);

    // LOAD at the same completion boundary must be accepted as well.
    load = 1;
    state_in_flat = expected[0];
    tick();
    load = 0;
    if ({busy, done} !== 2'b00 || state_out_flat !== expected[0])
      $fatal(1, "one-cycle load after !busy was dropped");
    launch();
    check_rounds(0);

    tick();
    if ({busy, done} !== 2'b00 || state_out_flat !== expected[24])
      $fatal(1, "done must pulse once and the completed state must hold");
    $display("PASS: 72 full-state Keccak rounds match XKCP; immediate START and LOAD accepted");
    $finish;
  end
endmodule
