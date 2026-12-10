-- Testbench integrado do Top_Level_Termo (modo Quarteto)
-- Envia sequencia de teclas PS/2 para 9 tentativas e salva os frames VGA (frame_q0.txt a frame_q9.txt).

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use STD.TEXTIO.ALL;
use IEEE.STD_LOGIC_TEXTIO.ALL;

entity tb_Top_Level_Quarteto is
end tb_Top_Level_Quarteto;

architecture sim of tb_Top_Level_Quarteto is

    component Top_Level_Termo
        Port (
            clk_50mhz : in  std_logic;
            rst_btn   : in  std_logic;
            ps2_clk   : in  std_logic;
            ps2_data  : in  std_logic;
            vga_hsync : out std_logic;
            vga_vsync : out std_logic;
            vga_r     : out std_logic_vector(3 downto 0);
            vga_g     : out std_logic_vector(3 downto 0);
            vga_b     : out std_logic_vector(3 downto 0)
        );
    end component;

    signal clk_tb       : std_logic := '0';
    signal rst_tb       : std_logic := '0';
    signal ps2_clk_tb   : std_logic := '1';
    signal ps2_data_tb  : std_logic := '1';

    signal vga_hsync_tb : std_logic;
    signal vga_vsync_tb : std_logic;
    signal vga_r_tb     : std_logic_vector(3 downto 0);
    signal vga_g_tb     : std_logic_vector(3 downto 0);
    signal vga_b_tb     : std_logic_vector(3 downto 0);

    signal clk_25MHz_tb : std_logic := '0';
    signal h_count_tb   : integer := 0;
    signal v_count_tb   : integer := 0;

    signal gravar_frame : boolean := false;
    signal frame_atual  : integer := 0;

    constant CLK_PERIOD      : time := 20 ns; -- 50 MHz
    constant PS2_HALF_PERIOD : time := 25 us; -- 20 kHz

begin

    DUT: Top_Level_Termo
        port map (
            clk_50mhz => clk_tb,
            rst_btn   => rst_tb,
            ps2_clk   => ps2_clk_tb,
            ps2_data  => ps2_data_tb,
            vga_hsync => vga_hsync_tb,
            vga_vsync => vga_vsync_tb,
            vga_r     => vga_r_tb,
            vga_g     => vga_g_tb,
            vga_b     => vga_b_tb
        );

    clk_process : process
    begin
        clk_tb <= '0'; wait for CLK_PERIOD / 2;
        clk_tb <= '1'; wait for CLK_PERIOD / 2;
    end process;

    process(clk_tb)
    begin
        if rising_edge(clk_tb) then
            clk_25MHz_tb <= not clk_25MHz_tb;
        end if;
    end process;

    -- Captura os pixels ativos (640x480) via TextIO para visualizacao no display.html
    process(clk_25MHz_tb)
        file file_RGB         : text;
        variable v_line       : line;
        variable v_rgb24      : std_logic_vector(23 downto 0);
        variable gravando_ant : boolean := false;
    begin
        if rising_edge(clk_25MHz_tb) then
            if rst_tb = '1' then
                h_count_tb <= 0;
                v_count_tb <= 0;
            else
                if h_count_tb = 799 then
                    h_count_tb <= 0;
                    if v_count_tb = 524 then
                        v_count_tb <= 0;
                    else
                        v_count_tb <= v_count_tb + 1;
                    end if;
                else
                    h_count_tb <= h_count_tb + 1;
                end if;

                if gravar_frame and (not gravando_ant) then
                    file_open(file_RGB, "frame_q" & integer'image(frame_atual) & ".txt", write_mode);
                end if;

                if gravar_frame then
                    if (h_count_tb < 640 and v_count_tb < 480) then
                        v_rgb24 := (vga_r_tb & "0000") & (vga_g_tb & "0000") & (vga_b_tb & "0000");
                        hwrite(v_line, v_rgb24);
                        writeline(file_RGB, v_line);
                    end if;
                end if;

                if (not gravar_frame) and gravando_ant then
                    file_close(file_RGB);
                end if;

                gravando_ant := gravar_frame;
            end if;
        end if;
    end process;

    -- Estimulo de uma partida completa de 9 tentativas no modo Quarteto
    process
        procedure enviar_byte_ps2(dado : in std_logic_vector(7 downto 0)) is
            variable paridade : std_logic := '1';
        begin
            for i in 0 to 7 loop
                paridade := paridade xor dado(i);
            end loop;

            ps2_data_tb <= '0';
            wait for PS2_HALF_PERIOD;
            ps2_clk_tb <= '0'; wait for PS2_HALF_PERIOD;
            ps2_clk_tb <= '1';

            for i in 0 to 7 loop
                ps2_data_tb <= dado(i);
                wait for PS2_HALF_PERIOD;
                ps2_clk_tb <= '0'; wait for PS2_HALF_PERIOD;
                ps2_clk_tb <= '1';
            end loop;

            ps2_data_tb <= paridade;
            wait for PS2_HALF_PERIOD;
            ps2_clk_tb <= '0'; wait for PS2_HALF_PERIOD;
            ps2_clk_tb <= '1';

            ps2_data_tb <= '1';
            wait for PS2_HALF_PERIOD;
            ps2_clk_tb <= '0'; wait for PS2_HALF_PERIOD;
            ps2_clk_tb <= '1';

            wait for 80 us;
        end procedure;

        procedure digitar_tecla(sc : in std_logic_vector(7 downto 0)) is
        begin
            enviar_byte_ps2(sc);
            enviar_byte_ps2(x"F0");
            enviar_byte_ps2(sc);
        end procedure;

        procedure enviar_chute(
            l1, l2, l3, l4, l5 : in std_logic_vector(7 downto 0)
        ) is
        begin
            digitar_tecla(l1);
            digitar_tecla(l2);
            digitar_tecla(l3);
            digitar_tecla(l4);
            digitar_tecla(l5);
            digitar_tecla(x"5A"); -- Enter
        end procedure;

        procedure capturar_frame(id : in integer) is
        begin
            frame_atual <= id;
            wait for 100 us;
            wait until falling_edge(vga_vsync_tb);
            gravar_frame <= true;
            wait until falling_edge(vga_vsync_tb);
            gravar_frame <= false;
            wait for 1 us;
            report "Frame " & integer'image(id) & " salvo em frame_q" & integer'image(id) & ".txt";
        end procedure;

    begin
        rst_tb      <= '1';
        ps2_clk_tb  <= '1';
        ps2_data_tb <= '1';
        wait for CLK_PERIOD * 20;
        rst_tb <= '0';
        wait for 50 us;

        -- Modo 3 (tecla '3' = 0x26)
        digitar_tecla(x"26");
        capturar_frame(0);

        -- Tentativas 1 a 9
        enviar_chute(x"2C", x"24", x"2D", x"3A", x"44"); -- TERMO
        capturar_frame(1);

        enviar_chute(x"4D", x"4B", x"1C", x"21", x"1C"); -- PLACA
        capturar_frame(2);

        enviar_chute(x"31", x"3C", x"2A", x"24", x"3A"); -- NUVEM
        capturar_frame(3);

        enviar_chute(x"23", x"43", x"1B", x"21", x"44"); -- DISCO
        capturar_frame(4);

        enviar_chute(x"1B", x"1C", x"4B", x"2C", x"44"); -- SALTO
        capturar_frame(5);

        enviar_chute(x"32", x"2D", x"3C", x"22", x"1C"); -- BRUXA
        capturar_frame(6);

        enviar_chute(x"21", x"1C", x"3A", x"4D", x"44"); -- CAMPO
        capturar_frame(7);

        enviar_chute(x"4D", x"44", x"2D", x"2C", x"1C"); -- PORTA
        capturar_frame(8);

        enviar_chute(x"4B", x"43", x"3A", x"4D", x"44"); -- LIMPO
        capturar_frame(9);

        assert false report "Simulacao concluida (frame_q0.txt a frame_q9.txt)." severity failure;
    end process;

end sim;
