class tb_apb_agent extends uvm_agent;
    `uvm_component_utils(tb_apb_agent)

    tb_apb_mon  mon;
    tb_apb_drv  drv;
    tb_apb_seqr seqr;

    function new(
        string name = "tb_apb_agent",
        uvm_component parent
    );
        super.new(name, parent);
    endfunction

    virtual function void build_phase(
        uvm_phase phase
    );
        super.build_phase(phase);
        mon = tb_apb_mon::type_id::create("mon", this);
        if (get_is_active() == UVM_ACTIVE) begin
            drv  = tb_apb_drv::type_id::create("drv", this);
            seqr = tb_apb_seqr::type_id::create("seqr", this);
        end
    endfunction

    virtual function void connect_phase(
        uvm_phase phase
    );
        super.connect_phase(phase);
        if (get_is_active() == UVM_ACTIVE) begin
            drv.seq_item_port.connect(seqr.seq_item_export);
        end
    endfunction
endclass
