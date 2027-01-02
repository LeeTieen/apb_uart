class tb_apb_mon extends uvm_monitor;
    `uvm_component_utils(tb_apb_mon)
    virtual tb_apb_if vif;
    uvm_analysis_port #(tb_apb_seq_item) ap;

    function new(
        string name = "tb_apb_mon",
        uvm_component parent
    );
        super.new(name, parent);
    endfunction

    virtual function void build_phase(
        uvm_phase phase
    );
        super.build_phase(phase);
        if (!uvm_config_db#(virtual tb_apb_if)::get(this, "", "vif", vif)) begin
            `uvm_fatal("VIF", "Virtual interface cannot be connected!");
        end
        ap = new("ap", this);
    endfunction

    virtual task run_phase(
        uvm_phase phase
    );
        tb_apb_seq_item tr;
        forever begin
            @(vif.mon_cb);
            if (vif.mon_cb.PRESETn === 1'b1 &&
                vif.mon_cb.PSEL    === 1'b1 &&
                vif.mon_cb.PENABLE === 1'b1 &&
                vif.mon_cb.PREADY  === 1'b1) begin
                tr = tb_apb_seq_item::type_id::create("tr");
                tr.write = vif.mon_cb.PWRITE;
                tr.addr  = vif.mon_cb.PADDR;
                tr.data  = vif.mon_cb.PWRITE ? vif.mon_cb.PWDATA : vif.mon_cb.PRDATA;
                ap.write(tr);
            end
        end
    endtask
endclass
