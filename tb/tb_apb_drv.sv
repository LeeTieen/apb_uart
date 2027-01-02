class tb_apb_drv extends uvm_driver#(tb_apb_seq_item);
    `uvm_component_utils(tb_apb_drv)
    virtual tb_apb_if vif;

    function new(
        string name = "tb_apb_drv",
        uvm_component parent
    );
        super.new(name, parent);
    endfunction

    virtual function  void build_phase(
        uvm_phase phase
    );
        super.build_phase(phase);
        if(!uvm_config_db#(virtual tb_apb_if)::get(this, "", "vif", vif)) begin
            `uvm_fatal("VIF", "Virtual interface cannot be connected!");
        end
    endfunction

    virtual task run_phase(
        uvm_phase phase
    );
        tb_apb_seq_item seq_item;
        time last_edge;

        vif.drv_cb.PSEL    <= 1'b0;
        vif.drv_cb.PENABLE <= 1'b0;
        vif.drv_cb.PWRITE  <= 1'b0;
        vif.drv_cb.PADDR   <= 32'h0;
        vif.drv_cb.PWDATA  <= 32'h0;
        wait (vif.PRESETn === 1'b1);
        @(vif.drv_cb);
        last_edge = $time;

        forever begin
            seq_item_port.get_next_item(seq_item);
            if (vif.PRESETn !== 1'b1) begin
                vif.drv_cb.PSEL    <= 1'b0;
                vif.drv_cb.PENABLE <= 1'b0;
                wait (vif.PRESETn === 1'b1);
                @(vif.drv_cb);
                last_edge = $time;
            end

            //IDLE
            if (seq_item.idle_cycles > 0)
                repeat (seq_item.idle_cycles) @(vif.drv_cb);
            else if ($time != last_edge)
                @(vif.drv_cb);

            //SETUP
            vif.drv_cb.PSEL    <= 1'b1;
            vif.drv_cb.PENABLE <= 1'b0;
            vif.drv_cb.PWRITE  <= seq_item.write;
            vif.drv_cb.PADDR   <= seq_item.addr;
            vif.drv_cb.PWDATA  <= seq_item.write ? seq_item.data : 32'h0;
            @(vif.drv_cb);

            //ACCESS
            vif.drv_cb.PENABLE <= 1'b1;
            do @(vif.drv_cb);
            while (vif.drv_cb.PREADY !== 1'b1);
            last_edge = $time;
            if (!seq_item.write) begin
                seq_item.data = vif.drv_cb.PRDATA;
            end

            //IDLE
            vif.drv_cb.PSEL    <= 1'b0;
            vif.drv_cb.PENABLE <= 1'b0;
            seq_item_port.item_done();
        end
    endtask
endclass