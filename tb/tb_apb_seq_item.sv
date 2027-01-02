class tb_apb_seq_item extends uvm_sequence_item;
    `uvm_object_utils(tb_apb_seq_item)

    rand bit            write;
    rand bit [ 31:0]    data;
    rand bit [ 31:0]    addr;
    rand int unsigned   idle_cycles;

    function new(
        string name = "tb_apb_seq_item"
    );
        super.new(name);
    endfunction

    constraint c_idle {
        idle_cycles inside {[0:3]};
    }

endclass