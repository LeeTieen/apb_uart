class tb_apb_seq extends uvm_sequence#(tb_apb_seq_item);
    `uvm_object_utils(tb_apb_seq)

    function new(
        string name = "tb_apb_seq"
    );
        super.new(name);
    endfunction

    virtual task body();
        tb_apb_seq_item seq_item;
        seq_item = tb_apb_seq_item::type_id::create("seq_item");
        start_item(seq_item);
        assert(seq_item.randomize());
        finish_item(seq_item);
    endtask
endclass