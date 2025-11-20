//---------------------------------------------------------------------------
// DUT - 564/464 Project
//---------------------------------------------------------------------------
`include "common.vh"

module MyDesign(
//---------------------------------------------------------------------------
//System signals
  input wire reset_n                      ,  
  input wire clk                          ,

//---------------------------------------------------------------------------
//Control signals
  input wire dut_valid                    , 
  output wire dut_ready                   ,

//---------------------------------------------------------------------------
//input SRAM interface
  output wire                           dut__tb__sram_input_write_enable  ,
  output wire [`SRAM_ADDR_RANGE     ]   dut__tb__sram_input_write_address ,
  output wire [`SRAM_DATA_RANGE     ]   dut__tb__sram_input_write_data    ,
  output wire [`SRAM_ADDR_RANGE     ]   dut__tb__sram_input_read_address  , 
  input  wire [`SRAM_DATA_RANGE     ]   tb__dut__sram_input_read_data     ,     

//weight SRAM interface
  output wire                           dut__tb__sram_weight_write_enable  ,
  output wire [`SRAM_ADDR_RANGE     ]   dut__tb__sram_weight_write_address ,
  output wire [`SRAM_DATA_RANGE     ]   dut__tb__sram_weight_write_data    ,
  output wire [`SRAM_ADDR_RANGE     ]   dut__tb__sram_weight_read_address  , 
  input  wire [`SRAM_DATA_RANGE     ]   tb__dut__sram_weight_read_data     ,     

//result SRAM interface
  output wire                           dut__tb__sram_result_write_enable  ,
  output wire [`SRAM_ADDR_RANGE     ]   dut__tb__sram_result_write_address ,
  output wire [`SRAM_DATA_RANGE     ]   dut__tb__sram_result_write_data    ,
  output wire [`SRAM_ADDR_RANGE     ]   dut__tb__sram_result_read_address  , 
  input  wire [`SRAM_DATA_RANGE     ]   tb__dut__sram_result_read_data     ,     

//scratchpad SRAM interface
  output wire                           dut__tb__sram_scratchpad_write_enable  ,
  output wire [`SRAM_ADDR_RANGE     ]   dut__tb__sram_scratchpad_write_address ,
  output wire [`SRAM_DATA_RANGE     ]   dut__tb__sram_scratchpad_write_data    ,
  output wire [`SRAM_ADDR_RANGE     ]   dut__tb__sram_scratchpad_read_address  , 
  input  wire [`SRAM_DATA_RANGE     ]   tb__dut__sram_scratchpad_read_data  

);

  parameter [3:0] IDLE = 4'b0000, 
  SIZE = 4'b0001,
  READ = 4'b0010,
  WAIT = 4'b0011,
  PREP = 4'b0100,	// Prepare I/O from result matrix and Scratch
  DEL_READ = 4'b0101, 	// READ with a delay for I/O from result matrix
  WRITE = 4'b0110, 
  WAIT2 = 4'b0111, 
  DEL_READ2 = 4'b1000,
  WRITE2 = 4'b1001,
  DONE = 4'b1010;
  
  reg [3:0] current_state, next_state;
  
  // Control signals
  reg have_sizes, c_full, clear_c_full, s_comp, z_comp;
  reg [2:0] update_A_addr, update_B_addr, update_C_addr, update_C_read, update_scratch_addr;
  reg [2:0] accumulate;
  reg C_valid, hold_C_valid; 
  reg [1:0] hold_RowCol;
  
  // SRAM interaction
  reg [15:0] A_addr, B_addr, C_addr, C_read_addr, scratch_read_addr;
  reg [31:0] A_data, B_data, C_data, scratch_data;
  reg [31:0] accum_result;
  wire [31:0] mac_result_z, mac_result_final;
  reg C_writeEnable; 
  
  // Store calculations
  reg [15:0] Arows, Acols, Bcols;
  reg [31:0] C_value;
  reg [2:0] set_weight_limit, set_c_limit; // Controling Total_Weight_Count
  reg [31:0] Num_B_values, Num_C_values, Num_S_values, Total_Weight_Count, Total_C_Count; 
  
  // Test
  reg start_count;
  reg [15:0] row_counter, col_counter;
  reg [15:0] hold_C_addr, hold_C_addr_2;
  reg beg_accum, hold_beg, hold_clear_cfull;
  reg hold_WE;
  
  reg[1:0] start_col;
  
  
  reg set_dut_ready;

  always @(posedge clk) begin
	if(!reset_n) begin 
		current_state <= IDLE; 
	end
	else begin
		current_state <= next_state;
	end
  end
  
  // controller
  always @(*)
  begin
	// Default assignments to prevent latches
	set_dut_ready = 1'b0;
	accumulate = 3'b000;
	update_A_addr = 3'b000;
	update_B_addr = 3'b000;
	update_C_addr = 3'b000;
	update_C_read = 3'b000;
	update_scratch_addr = 3'b000;
	hold_RowCol = 2'b00;
	C_valid = 1'b0;
	start_count = 1'b0;
	start_col = 2'b00;
	beg_accum = 1'b0;
	set_weight_limit = 2'b00;
	set_c_limit = 2'b00;
	clear_c_full = 1'b0;
	next_state = IDLE;
	
	if(reset_n)
	begin 
		case(current_state)
			IDLE: 
			begin
				set_dut_ready = 1'b1; 
				accumulate = 3'b000;
				update_A_addr = 3'b000;
				update_B_addr = 3'b000;
				update_C_addr = 3'b000;
				update_C_read = 3'b000;
				update_scratch_addr = 3'b000;
				hold_RowCol = 2'b00;
				C_valid = 1'b0;
				start_count = 0;
				start_col = 0;
				beg_accum = 0;
				set_weight_limit = 0;
				set_c_limit = 0;
				clear_c_full = 0;
				
				if(dut_valid) next_state = SIZE; 
				else next_state = IDLE;
			end
				
			SIZE:
			begin
				set_dut_ready = 1'b0;
				accumulate = 3'b000; 
				update_A_addr = 3'b000;
				update_B_addr = 3'b000;
				update_C_addr = 3'b000;
				update_C_read = 3'b000;
				update_scratch_addr = 3'b000;
				hold_RowCol = 2'b01;
				C_valid = 1'b0;
				start_count = 0;
				start_col = 0;
				beg_accum = 0;
				set_weight_limit = 0;
				set_c_limit = 0;
				clear_c_full = 0;
				
				if(have_sizes)
				begin
					next_state = READ;
					hold_RowCol = 2'b10;
					update_A_addr = 3'b010;
					update_B_addr = 3'b010;
				end
				else next_state = SIZE;
			end
				
			READ:
			begin
				set_dut_ready = 1'b0;
				accumulate = 3'b001; 
				start_count = 1;
				start_col = 0;
				hold_RowCol = 2'b10;
				set_weight_limit = 1;
				set_c_limit = 1;
				clear_c_full = 0;
				update_C_read = 3'b000;
				update_scratch_addr = 3'b000;
				
				if(A_addr >= 1) beg_accum = 1;
				else beg_accum = 0;
				
				if(B_addr >= Total_Weight_Count)
				begin
					C_valid = 1'b1;
					update_C_addr = 3'b010;
					update_A_addr = 3'b010;	
					update_B_addr = 3'b011;			
				end
				else if(row_counter >= Acols && (!c_full || clear_c_full))
				begin
					C_valid = 1'b1;
					update_C_addr = 3'b010;
					update_A_addr = 3'b011; 
					update_B_addr = 3'b010;
				end
				else 
				begin
					C_valid = 1'b0;
					update_C_addr = 3'b001;
					update_A_addr = 3'b010;
					update_B_addr = 3'b010;
				end
				
				if(c_full) begin
					next_state = WAIT;
				end
				else next_state = READ;
			end
				
			WAIT:
			begin
				set_dut_ready = 1'b0;
				accumulate = 3'b000; 
				update_A_addr = 3'b100;
				update_B_addr = 3'b100;
				update_C_addr = 3'b001;
				update_C_read = 3'b000;
				update_scratch_addr = 3'b000;
				hold_RowCol = 2'b10;
				C_valid = 1'b0;
				start_count = 0;
				start_col = 0;
				clear_c_full = 1;
				beg_accum = 1;
				if( Total_Weight_Count == Num_B_values ) begin
					set_weight_limit = 2;
					set_c_limit = 2;
					next_state = READ;
				end
				else if (Total_Weight_Count == (Num_B_values << 1)) begin
					set_weight_limit = 3;
					set_c_limit = 3;
					next_state = READ;
				end 
				else begin
					set_weight_limit = 1;
					set_c_limit = 1;
					next_state = PREP;
				end
			end
			
			PREP:
			begin
				set_dut_ready = 1'b0;
				accumulate = 3'b000; 
				update_A_addr = 3'b010;
				update_B_addr = 3'b010;
				update_C_addr = 3'b001;
				update_C_read = 3'b000;
				update_scratch_addr = 3'b011;
				hold_RowCol = 2'b10;
				C_valid = 1'b0;
				start_count = 0;
				start_col = 0;
				set_weight_limit = 1;
				set_c_limit = 1;
				next_state = DEL_READ;
				clear_c_full = 1;
				beg_accum = 0;
			end
			
			DEL_READ:
			begin
				set_dut_ready = 1'b0;
				accumulate = 3'b011; 
				update_A_addr = 3'b000;
				update_B_addr = 3'b000;
				update_C_addr = 3'b001;
				hold_RowCol = 2'b10;
				start_count = 1;
				start_col = 0;
				clear_c_full = 0;
				beg_accum = 1;
				set_weight_limit = 1;	// Hold value 
				set_c_limit = 1;		// Hold value 
				
				if(s_comp) begin
					C_valid = 0;
					update_C_read = 3'b001;
					update_scratch_addr = 3'b001;
					next_state = WAIT2;
				end
				else if((scratch_read_addr + 1) >= (Num_C_values<<1)) //next_state <= WRITE;
				begin
					C_valid = 1;
					update_C_read = 3'b010;
					update_scratch_addr = 3'b011;
					next_state = WRITE;
				end
				else if ( row_counter >= Bcols) begin
					C_valid = 1;
					update_C_read = 3'b011;
					update_scratch_addr = 3'b010;
					next_state = WRITE;
				end
				else begin
					C_valid = 0;
					update_C_read = 3'b010;
					update_scratch_addr = 3'b010;
					next_state = DEL_READ;
				end
			end
			
			WRITE:
			begin
				set_dut_ready = 1'b0;		
				accumulate = 3'b011; 	// Clear accum
				update_A_addr = 3'b001; // Hold
				update_B_addr = 3'b001; // Hold
				update_C_addr = 3'b001; // Hold
				update_C_read = 3'b001;	// Hold
				update_scratch_addr = 3'b001; // Hold
				hold_RowCol = 2'b10;
				start_count = 0;
				set_weight_limit = 1;
				set_c_limit = 1;
				next_state = IDLE;
				clear_c_full = 1;
				beg_accum = 0;
				start_col = 0;
				C_valid = 1'b0;
				if(s_comp)begin
					update_C_addr = 3'b001;
					next_state = WAIT2;
				end
				else if(hold_WE) begin
					update_C_addr = 3'b010;
					next_state = DEL_READ;
				end
				else begin 
					update_C_addr = 3'b001;
					next_state = WRITE;
				end 
			end
			WAIT2:
			begin
				set_dut_ready = 1'b0;
				accumulate = 3'b000; 
				update_A_addr = 3'b001;
				update_B_addr = 3'b001;
				update_C_addr = 3'b001;
				update_C_read = 3'b100;
				update_scratch_addr = 3'b110;
				hold_RowCol = 2'b10;
				C_valid = 1'b0;
				start_count = 0;
				start_col = 0;
				set_weight_limit = 1;
				set_c_limit = 1;
				next_state = DEL_READ2;
				clear_c_full = 1;
				beg_accum = 0;
			end
			DEL_READ2:
			begin
				set_dut_ready = 1'b0;
				accumulate = 3'b011; 
				update_A_addr = 3'b000;
				update_B_addr = 3'b000;
				update_C_addr = 3'b001;
				hold_RowCol = 2'b10;
				start_count = 1;
				clear_c_full = 0;
				beg_accum = 1;
				//start_col = 0;
				set_weight_limit = 1;	// Hold value 
				set_c_limit = 1;		// Hold value 
				
				if(row_counter >= Arows) begin
					C_valid = 1;
					if(col_counter >= Bcols) begin
						start_col = 0;
						update_C_read = 3'b010;
						update_scratch_addr = 3'b101;
					end
					else begin
						start_col = 2;
						update_C_read = 3'b110;
						update_scratch_addr = 3'b111;
					end
					next_state = WRITE2;
				end
				else begin
					start_col = 1;
					C_valid = 0;
					update_C_read = 3'b010;
					update_scratch_addr = 3'b100;
					next_state = DEL_READ2;
				end
			end
			
			WRITE2:
			begin
				set_dut_ready = 1'b0;		
				accumulate = 3'b011; 	// Clear accum
				update_A_addr = 3'b001; // Hold
				update_B_addr = 3'b001; // Hold
				update_C_read = 3'b001;	// Hold
				update_scratch_addr = 3'b001; // Hold
				hold_RowCol = 2'b10;
				start_count = 1'b0;
				set_weight_limit = 2'b01;
				set_c_limit = 2'b01;
				clear_c_full = 1'b1;
				beg_accum = 1'b0;
				C_valid = 1'b0;
				start_col = 2'b01;
				if(z_comp)begin
					update_C_addr = 3'b001;
					next_state = IDLE;
				end
				else if(hold_WE) begin
					update_C_addr = 3'b010;
					next_state = DEL_READ2;
				end
				else begin 
					update_C_addr = 3'b001;
					next_state = WRITE2;
				end 
			end
			
			default:
			begin
				set_dut_ready = 1'b1; 
				accumulate = 3'b000;
				update_A_addr = 3'b000;
				update_B_addr = 3'b000;
				update_C_addr = 3'b000;
				update_C_read = 3'b000;
				update_scratch_addr = 3'b000;
				hold_RowCol = 2'b00;
				C_valid = 1'b0;
				start_count = 0;
				start_col = 0;
				beg_accum = 0;
				set_weight_limit = 0;
				set_c_limit = 0;
				clear_c_full = 0;
				
				if(dut_valid) next_state = SIZE; 
				else next_state = IDLE;
			end
			
			
		endcase
	end 
	else begin
		// Reset condition - override defaults
		set_dut_ready = 1'b1;
		next_state = IDLE;
	end
  end
  
  assign mac_result_z = A_data * B_data;
  assign mac_result_final = C_data * scratch_data;
  
  // datapath 
  always @ (posedge clk)
  begin
	if(reset_n)
	begin
		// A + B data
		hold_C_valid <= C_valid;
		hold_beg <= beg_accum;
		hold_clear_cfull <= c_full;
		hold_WE <= C_writeEnable;
		
		case(accumulate)
			3'b000: accum_result <= 0;
			3'b001:
			begin
				if(hold_C_valid || hold_beg == 0 || hold_clear_cfull) accum_result <= 0;
				else accum_result <= accum_result + mac_result_z;
			end
			3'b010: accum_result <= accum_result;
			3'b011:
			begin
				if(hold_C_valid || hold_beg == 0) accum_result <= 0;
				else accum_result <= accum_result + mac_result_final;
			end
			default: accum_result <= 0;
		endcase
			
		case(update_A_addr) // Change A SRAM address
			3'b000: A_addr <= 16'b0;
			3'b001: A_addr <= A_addr;
			3'b010:	A_addr <= A_addr + 1; 
			3'b011: A_addr <= A_addr - (Acols - 1);
			3'b100: A_addr <= 1;
			default: A_addr <= 16'b0;
		endcase
		
		case(update_B_addr) // Change B SRAM address
			3'b000: B_addr <= 16'b0;
			3'b001: B_addr <= B_addr;
			3'b010: B_addr <= B_addr + 1; 
			3'b011: B_addr <= B_addr - (Num_B_values-1);
			3'b100: B_addr <= Total_Weight_Count+1;
			default: B_addr <= 16'b0;
		endcase
		
		case(update_C_addr) // Change C SRAM address
			3'b000: C_addr <= 16'b0;
			3'b001: C_addr <= C_addr;
			3'b010: C_addr <= C_addr + 1; 
			default: C_addr <= 16'b0;
		endcase
		
		case(update_C_read)
			3'b000: C_read_addr <= 16'b0;
			3'b001: C_read_addr <= C_read_addr;
			3'b010: C_read_addr <= C_read_addr + 1;
			3'b011: C_read_addr <= C_read_addr - (Bcols - 1);
			3'b100: C_read_addr <= Total_C_Count;
			3'b101: C_read_addr <= C_read_addr - (Num_S_values-1);
			3'b110: C_read_addr <= C_read_addr - (Arows - 1);
			default: C_read_addr <= 16'b0;
		endcase
		
		case(update_scratch_addr)
			3'b000: scratch_read_addr <= 16'b0;
			3'b001: scratch_read_addr <= scratch_read_addr;
			3'b010: scratch_read_addr <= scratch_read_addr + 1;
			3'b011: scratch_read_addr <= Num_C_values;
			3'b100: scratch_read_addr <= scratch_read_addr + Bcols;
			3'b101: scratch_read_addr <= scratch_read_addr - (Num_C_values-1);
			3'b110: scratch_read_addr <= Num_C_values << 1;
			3'b111: scratch_read_addr <= (Num_C_values << 1) + col_counter;
			default: scratch_read_addr <= 16'b0;
		endcase
		
		hold_C_addr_2 <= C_addr;
		hold_C_addr <= hold_C_addr_2;
		
		// Is the C matrix done being calculated?
		if(hold_C_addr == (Total_C_Count) && !clear_c_full && have_sizes) c_full <= 1;
		else c_full <= 0;
		
		if(C_addr == (Total_C_Count+Num_S_values) && !clear_c_full && have_sizes) s_comp <= 1;
		else s_comp <= 0;
		
		if(C_addr == (Total_C_Count+Num_S_values+Num_C_values) && !clear_c_full && have_sizes) z_comp <= 1; 
		else z_comp <= 0;
		
		// Have the sizes of B matrix and C matrix been calculated?
		if(Num_B_values != 0 && Num_C_values != 0) have_sizes <= 1; 
		else have_sizes <= 0;
		
		// Gets matrix sizes
		case(hold_RowCol)
			2'b00: begin
				Arows <= 0;
				Acols <= 0;
				Bcols <= 0;
				Num_C_values <= 0;
				Num_B_values <= 0;
				Num_S_values <= 0;
				end
			2'b01: begin
				Arows <= A_data[31:16];
				Acols <= A_data[15:0];
				Bcols <= B_data[15:0];
				Num_C_values <= Arows*Bcols;
				Num_B_values <= Acols*Bcols;
				Num_S_values <= Arows*Arows;
				end
			2'b10: begin
				Arows <= Arows;
				Acols <= Acols;
				Bcols <= Bcols;
				Num_C_values <= Num_C_values;
				Num_B_values <= Num_B_values;
				Num_S_values <= Num_S_values;
				end  
			default: begin
				Arows <= 0;
				Acols <= 0;
				Bcols <= 0;
				Num_C_values <= 0;
				Num_B_values <= 0;
				Num_S_values <= 0;
			end
		endcase
		
		case(set_weight_limit)
			2'b00: Total_Weight_Count <= Num_B_values;
			2'b01: Total_Weight_Count <= Total_Weight_Count;
			2'b10: Total_Weight_Count <= Num_B_values << 1;
			2'b11: Total_Weight_Count <= (Num_B_values << 1) + Num_B_values;
			default: Total_Weight_Count <= 0;
		endcase
		
		case(set_c_limit)
			2'b00: Total_C_Count <= Num_C_values;
			2'b01: Total_C_Count <= Total_C_Count;
			2'b10: Total_C_Count <= Num_C_values << 1;
			2'b11: Total_C_Count <= (Num_C_values << 1) + Num_C_values;
			default: Total_C_Count <= 0;
		endcase
		
		if(hold_C_valid) begin
			C_writeEnable <= 1'b1;
			if(accumulate == 3) C_value <= accum_result + mac_result_final;
			else
			C_value <= accum_result + mac_result_z;
		end
		else begin
			C_writeEnable <= 1'b0;
			C_value <= 32'bX;
		end
		
		// Counts to number of values in a row		
		if(start_count) begin
			if(C_valid) row_counter <= 1;
			else row_counter <= row_counter + 1;
		end
		else row_counter <= 1;
		
		case(start_col)
			2'b00: col_counter <= 1;
			2'b01: col_counter <= col_counter;
			2'b10: col_counter <= col_counter + 1;
			default: col_counter <= 1;
		endcase
		
	end
	// Reset 
	else
	begin
		A_addr <= 16'b0;
		B_addr <= 16'b0;
		C_addr <= 16'b0;
		C_read_addr <= 16'b0;
		scratch_read_addr <= 16'b0;
		
		C_value <= 0;
		have_sizes <= 0;
		Arows <= 0;
		Acols <= 0;
		Bcols <= 0;
		hold_C_addr_2 <= 0;
		hold_C_addr <= 0;
		hold_C_valid <= 0;
		c_full <= 0;
		
		Num_B_values <= 0;
		Num_C_values <= 0;
		Total_Weight_Count <= 0;
		Total_C_Count <= 0;
		
		C_writeEnable <= 0;
		row_counter <= 0;
		col_counter <= 1;
		accum_result <= 0;
	end
  end
  
  assign dut_ready = set_dut_ready;
  
  assign A_data = tb__dut__sram_input_read_data;
  assign dut__tb__sram_input_read_address = A_addr;
  
  assign B_data = tb__dut__sram_weight_read_data;
  assign dut__tb__sram_weight_read_address = B_addr;
  
  assign C_data = tb__dut__sram_result_read_data;
  assign dut__tb__sram_result_read_address = C_read_addr;
  
  assign dut__tb__sram_result_write_address = hold_C_addr;
  assign dut__tb__sram_result_write_data = C_value;
  assign dut__tb__sram_result_write_enable = C_writeEnable;
  
  assign scratch_data = tb__dut__sram_scratchpad_read_data;
  assign dut__tb__sram_scratchpad_read_address = scratch_read_addr;
  
  assign dut__tb__sram_scratchpad_write_address = hold_C_addr;
  assign dut__tb__sram_scratchpad_write_data = C_value;
  assign dut__tb__sram_scratchpad_write_enable = C_writeEnable;
  
  assign dut__tb__sram_input_write_enable = 0;
  assign dut__tb__sram_weight_write_enable = 0;
  assign dut__tb__sram_input_write_address = 0;

endmodule
