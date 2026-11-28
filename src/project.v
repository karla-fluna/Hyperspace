//Salto al hiperespacio!!! - KFL

`default_nettype none

module tt_um_vga_kfl_slHyp(
  input  wire [7:0] ui_in,    // Dedicated inputs
  output wire [7:0] uo_out,   // Dedicated outputs
  input  wire [7:0] uio_in,   // IOs: Input path
  output wire [7:0] uio_out,  // IOs: Output path
  output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
  input  wire       ena,      // always 1 when the design is powered, so you can ignore it
  input  wire       clk,      // clock
  input  wire       rst_n     // reset_n - low to reset
);

  // ---------------- Senales VGA ----------------
  wire hsync, vsync, video_active;
  wire [9:0] pix_x, pix_y;
  reg  [1:0] R, G, B;

  // TinyVGA PMOD
  assign uo_out  = {hsync, B[0], G[0], R[0], vsync, B[1], G[1], R[1]};
  assign uio_out = 0;
  assign uio_oe  = 0;
  wire _unused_ok = &{ena, ui_in[7:1], uio_in};

  hvsync_generator hvsync_gen(
    .clk(clk), .reset(~rst_n),
    .hsync(hsync), .vsync(vsync), .display_on(video_active),
    .hpos(pix_x), .vpos(pix_y)
  );

  // 1 pulso por cuadro (60xs)
  wire frame_tick = (pix_x == 10'd0) && (pix_y == 10'd480);

  // animacion
  reg  [3:0]  warp;   // 0 = slow, 15 = vFinal
  reg  [1:0]  sub;    // cambio
  reg  [9:0]  pos;    // distancia recorrida por las estrellas

  always @(posedge clk) begin
    if (~rst_n) begin
      warp <= 4'd0;
      sub  <= 2'd0;
      pos  <= 10'd0;
    end else if (frame_tick) begin
      sub <= sub + 2'd1;
      pos <= pos + {6'd0, warp} + 10'd1;          // mas warp = mas rapido
      if (ui_in[0]) begin
        if (warp != 4'd15 && sub == 2'd0) warp <= warp + 4'd1;   // acelera (1s)
      end else begin
        if (warp != 4'd0 && sub[0]) warp <= warp - 4'd1;         // frena (0.5s)
      end
    end
  end

  // ---------------- Estrellas ----------------
  wire [7:0] row   = pix_y[8:1];
  wire [9:0] mix0  = row * 10'd389;                          // 1ra mezcla
  wire [9:0] mix1  = mix0 ^ {row[4:0], row[7:3]};            // rotar y combinar
  wire [9:0] start = mix1 ^ (mix1 >> 4) ^ (mix1 * 10'd5);    // pos inicial
  wire [4:0] lay_m = row[4:0] * 5'd5;                       
  wire [1:0] layer = lay_m[4:3];
  wire _unused_lay = &{lay_m[2:0]};                         
  wire [1:0] shift = (layer == 2'd3) ? 2'd2 : layer;         // velocidad: x1, x2, x4, x4
  wire [1:0] level = (layer == 2'd0) ? 2'd1 :
                     (layer == 2'd1) ? 2'd2 : 2'd3;           // brillo

  wire [9:0]  travel = pos << shift;
  wire [9:0]  d      = pix_x + start + travel;          // distancia a la cabeza de la estrella
  wire [6:0]  streak = {3'd0, warp} << shift;                // largo extra de la estela
  wire [6:0]  len    = 7'd1 + streak;

  wire on_row = (pix_y[0] == 1'b0);
  wire star   = on_row && (d < {3'd0, len});
  wire head   = on_row && (d == 10'd0);

  // ---------------- Color ----------------
  wire [1:0] bg_blue = warp[3] ? 2'd1 : 2'd0;               // fondo azul

  always @(*) begin
    if (!video_active) begin
      {R, G, B} = 6'b00_00_00;
    end else if (star) begin
      if (warp == 4'd0 || head) {R, G, B} = {level, level, level};   // estrella blanca/gris
      else                      {R, G, B} = {level - 2'd1, level - 2'd1, 2'd3};   // estela azulada
    end else begin
      {R, G, B} = {2'd0, 2'd0, bg_blue};
    end
  end

endmodule
