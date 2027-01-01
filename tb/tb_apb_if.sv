interface tb_apb_if(
    input logic   PCLK

);
    logic         PRESETn;
    logic         PWRITE;
    logic [ 31:0] PWDATA;
    logic [ 31:0] PADDR;
    logic         PENABLE;
    logic         PSEL;
    logic         PREADY;
    logic [ 31:0] PRDATA;
    logic         IRQ;

    clocking drv_cb @(posedge PCLK);
        default input #1step output #0;
        output PWRITE, PWDATA, PADDR, PENABLE, PSEL;
        input PRESETn, PREADY, PRDATA, IRQ;
    endclocking

    clocking mon_cb @(posedge PCLK);
        default input #1step;
        input PWRITE, PWDATA, PADDR, PENABLE, PSEL;
        input PRESETn, PREADY, PRDATA, IRQ;
    endclocking

    task apply_reset(int cycles = 5);
        PRESETn = 1'b0;
        repeat (cycles) @(posedge PCLK);
        PRESETn = 1'b1;
    endtask

endinterface