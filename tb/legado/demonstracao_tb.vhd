-- Testbench legado do Controlador_VGA (revisao anterior com tipo_mapa_tela 40x30)
-- Gera rgb_caracteres.txt com todo o alfabeto (0 a 26) nas 7 paletas de cores.

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use STD.TEXTIO.ALL;
use IEEE.STD_LOGIC_TEXTIO.ALL;
use work.termo_pkg.all;

entity tb_Exibicao_Caracteres is
end tb_Exibicao_Caracteres;

architecture sim of tb_Exibicao_Caracteres is

    component Controlador_VGA
        Port (
            clk         : in  std_logic;
            rst         : in  std_logic;
            matriz_tela : in  tipo_mapa_tela;
            vga_hsync   : out std_logic;
            vga_vsync   : out std_logic;
            vga_r       : out std_logic_vector(3 downto 0);
            vga_g       : out std_logic_vector(3 downto 0);
            vga_b       : out std_logic_vector(3 downto 0)
        );
    end component;

    signal clk_tb       : std_logic := '0';
    signal rst_tb       : std_logic := '0';
    signal matriz_tb    : tipo_mapa_tela;

    signal vga_hsync_tb : std_logic;
    signal vga_vsync_tb : std_logic;
    signal vga_r_tb     : std_logic_vector(3 downto 0);
    signal vga_g_tb     : std_logic_vector(3 downto 0);
    signal vga_b_tb     : std_logic_vector(3 downto 0);

    signal clk_25MHz_tb : std_logic := '0';
    signal h_count_tb   : integer := 0;
    signal v_count_tb   : integer := 0;
    signal gravar_frame : boolean := false;

    constant CLK_PERIOD : time := 20 ns;

begin

    process(clk_tb)
    begin
        if rising_edge(clk_tb) then
            clk_25MHz_tb <= not clk_25MHz_tb;
        end if;
    end process;

    INST_VGA: Controlador_VGA port map (
        clk         => clk_tb,
        rst         => rst_tb,
        matriz_tela => matriz_tb,
        vga_hsync   => vga_hsync_tb,
        vga_vsync   => vga_vsync_tb,
        vga_r       => vga_r_tb,
        vga_g       => vga_g_tb,
        vga_b       => vga_b_tb
    );

    clk_process : process
    begin
        clk_tb <= '0'; wait for CLK_PERIOD / 2;
        clk_tb <= '1'; wait for CLK_PERIOD / 2;
    end process;

    -- Monta grade estatica com as 7 paletas e os 27 sprites (vazio + A..Z)
    process
    begin
        matriz_tb <= (others => (others => PALETA_TITULO & LETRA_VAZIA));

        for c in 0 to 26 loop
            matriz_tb(11, 6 + c) <= PALETA_CINZA     & std_logic_vector(to_unsigned(c, 5));
            matriz_tb(12, 6 + c) <= PALETA_AMARELA   & std_logic_vector(to_unsigned(c, 5));
            matriz_tb(13, 6 + c) <= PALETA_VERDE     & std_logic_vector(to_unsigned(c, 5));
            matriz_tb(14, 6 + c) <= PALETA_DIGITANDO & std_logic_vector(to_unsigned(c, 5));
            matriz_tb(15, 6 + c) <= PALETA_BLOQUEADO & std_logic_vector(to_unsigned(c, 5));
            matriz_tb(16, 6 + c) <= PALETA_CURSOR    & std_logic_vector(to_unsigned(c, 5));
            matriz_tb(17, 6 + c) <= PALETA_TITULO    & std_logic_vector(to_unsigned(c, 5));
        end loop;
        wait;
    end process;

    -- Exportacao dos pixels ativos em hexadecimal (24 bits)
    process(clk_25MHz_tb)
        file file_RGB    : text open write_mode is "rgb_caracteres.txt";
        variable v_line  : line;
        variable v_rgb24 : std_logic_vector(23 downto 0);
    begin
        if rising_edge(clk_25MHz_tb) then
            if rst_tb = '1' then
                h_count_tb <= 0;
                v_count_tb <= 0;
            else
                if h_count_tb = 799 then
                    h_count_tb <= 0;
                    if v_count_tb = 524 then v_count_tb <= 0; else v_count_tb <= v_count_tb + 1; end if;
                else
                    h_count_tb <= h_count_tb + 1;
                end if;

                if gravar_frame then
                    if (h_count_tb < 640 and v_count_tb < 480) then
                        v_rgb24 := (vga_r_tb & "0000") & (vga_g_tb & "0000") & (vga_b_tb & "0000");
                        hwrite(v_line, v_rgb24);
                        writeline(file_RGB, v_line);
                    end if;
                end if;
            end if;
        end if;
    end process;

    process
    begin
        rst_tb <= '1';
        wait for CLK_PERIOD * 10;
        rst_tb <= '0';

        wait until falling_edge(vga_vsync_tb);
        gravar_frame <= true;
        wait until falling_edge(vga_vsync_tb);
        gravar_frame <= false;

        assert false report "Arquivo rgb_caracteres.txt gerado." severity failure;
    end process;

end sim;
