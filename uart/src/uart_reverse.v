module uart_reverse(
	input                        clk,
	input                        rst,
	input                        uart_rx,
	output                       uart_tx
);

parameter                        CLK_FRE  = 27;
parameter                        UART_FRE = 115200;
parameter                        MAX_CHARS = 16;

localparam                       IDLE      = 0;
localparam                       RECEIVE   = 1;
localparam                       SEND      = 2;

reg[7:0]                         tx_data;
reg                              tx_data_valid;
wire                             tx_data_ready;
reg[7:0]                         tx_cnt;
wire[7:0]                        rx_data;
wire                             rx_data_valid;
wire                             rx_data_ready;
reg[2:0]                        state;
reg[7:0]                         rx_buf [0:MAX_CHARS-1];
reg[7:0]                         rx_cnt;
reg                              sending;

wire rst_n = !rst;

assign rx_data_ready = 1'b1;

always@(posedge clk or negedge rst_n)
begin
	if(rst_n == 1'b0)
	begin
		rx_cnt <= 8'd0;
		state <= IDLE;
		tx_cnt <= 8'd0;
		tx_data_valid <= 1'b0;
		sending <= 1'b0;
	end
	else
	case(state)
		IDLE:
			state <= RECEIVE;
		RECEIVE:
		begin
			if(rx_data_valid == 1'b1)
			begin
				if(rx_data == 8'h0A && rx_cnt > 0)
				begin
					state <= SEND;
				end
				else if(rx_cnt >= MAX_CHARS - 1)
				begin
					state <= SEND;
				end
				else
				begin
					rx_buf[rx_cnt] <= rx_data;
					rx_cnt <= rx_cnt + 8'd1;
				end
			end
		end
		SEND:
		begin
			if(sending == 1'b0)
			begin
				tx_data <= rx_buf[rx_cnt - 1 - tx_cnt];
				tx_data_valid <= 1'b1;
				sending <= 1'b1;
			end
			else if(tx_data_ready)
			begin
				tx_data_valid <= 1'b0;
				if(tx_cnt < rx_cnt - 1)
				begin
					tx_cnt <= tx_cnt + 8'd1;
					sending <= 1'b0;
				end
				else
				begin
					tx_cnt <= 8'd0;
					rx_cnt <= 8'd0;
					state <= IDLE;
				end
			end
		end
		default:
			state <= IDLE;
	endcase
end

uart_rx#(
	.CLK_FRE(CLK_FRE),
	.BAUD_RATE(UART_FRE)
) uart_rx_inst
(
	.clk                        (clk                      ),
	.rst_n                      (rst_n                    ),
	.rx_data                    (rx_data                  ),
	.rx_data_valid              (rx_data_valid            ),
	.rx_data_ready              (rx_data_ready            ),
	.rx_pin                     (uart_rx                  )
);

uart_tx#(
	.CLK_FRE(CLK_FRE),
	.BAUD_RATE(UART_FRE)
) uart_tx_inst
(
	.clk                        (clk                      ),
	.rst_n                      (rst_n                    ),
	.tx_data                    (tx_data                  ),
	.tx_data_valid              (tx_data_valid            ),
	.tx_data_ready              (tx_data_ready            ),
	.tx_pin                     (uart_tx                  )
);
endmodule