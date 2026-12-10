-- Testbench legado de Montador_Matriz + Controlador_VGA
-- Referente a revisao anterior com matriz 40x30 (tipo_mapa_tela) e historico de analises aninhado.
-- Gera rgb_termo.txt, rgb_dueto.txt e rgb_quarteto.txt em uma unica simulacao.

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use STD.TEXTIO.ALL;
use IEEE.STD_LOGIC_TEXTIO.ALL;
use work.termo_pkg.all;

entity tb_Video_Integrado is
end tb_Video_Integrado;

architecture sim of tb_Video_Integrado is

    component Montador_Matriz
        Port (
            clk             : in  std_logic;
            rst             : in  std_logic;
            modo_jogo       : in  integer range 1 to 3;
            linha_atual     : in  integer range 0 to 9;
            cursor_atual    : in  integer range 0 to 5;
            palavra_dig     : in  tipo_palavra;
            hist_palavras   : in  tipo_historico_palavras;
            hist_analises   : in  tipo_vetor_historico_analises;
            vitorias_in     : in  std_logic_vector(3 downto 0);
            matriz_tela_out : out tipo_mapa_tela
        );
    end component;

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

    signal clk_tb : std_logic := '0';
    signal rst_tb : std_logic := '0';

    signal modo_jogo_tb     : integer range 1 to 3 := 1;
    signal linha_atual_tb   : integer range 0 to 9 := 0;
    signal cursor_atual_tb  : integer range 0 to 5 := 0;
    signal palavra_dig_tb   : tipo_palavra := (others => LETRA_VAZIA);
    signal hist_palavras_tb : tipo_historico_palavras := (others => (others => LETRA_VAZIA));
    signal hist_analises_tb : tipo_vetor_historico_analises := (others => (others => (others => ANALISE_NULA)));
    signal vitorias_tb      : std_logic_vector(3 downto 0) := "0000";

    signal matriz_tela_fio  : tipo_mapa_tela;
    signal vga_hsync_tb     : std_logic;
    signal vga_vsync_tb     : std_logic;
    signal vga_r_tb         : std_logic_vector(3 downto 0);
    signal vga_g_tb         : std_logic_vector(3 downto 0);
    signal vga_b_tb         : std_logic_vector(3 downto 0);

    signal clk_25MHz_tb     : std_logic := '0';
    signal h_count_tb       : integer := 0;
    signal v_count_tb       : integer := 0;
    signal gravar_cenario   : integer := 0;

    constant CLK_PERIOD     : time := 20 ns;

begin

    process(clk_tb)
    begin
        if rising_edge(clk_tb) then
            clk_25MHz_tb <= not clk_25MHz_tb;
        end if;
    end process;

    INST_MONTADOR: Montador_Matriz port map (
        clk             => clk_tb,
        rst             => rst_tb,
        modo_jogo       => modo_jogo_tb,
        linha_atual     => linha_atual_tb,
        cursor_atual    => cursor_atual_tb,
        palavra_dig     => palavra_dig_tb,
        hist_palavras   => hist_palavras_tb,
        hist_analises   => hist_analises_tb,
        vitorias_in     => vitorias_tb,
        matriz_tela_out => matriz_tela_fio
    );

    INST_VGA: Controlador_VGA port map (
        clk         => clk_tb,
        rst         => rst_tb,
        matriz_tela => matriz_tela_fio,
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

    process(clk_25MHz_tb)
        file file_TERMO    : text open write_mode is "rgb_termo.txt";
        file file_DUETO    : text open write_mode is "rgb_dueto.txt";
        file file_QUARTETO : text open write_mode is "rgb_quarteto.txt";
        variable v_line    : line;
        variable v_rgb24   : std_logic_vector(23 downto 0);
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

                if gravar_cenario > 0 then
                    if (h_count_tb < 640 and v_count_tb < 480) then
                        v_rgb24 := (vga_r_tb & "0000") & (vga_g_tb & "0000") & (vga_b_tb & "0000");
                        if gravar_cenario = 1 then
                            hwrite(v_line, v_rgb24); writeline(file_TERMO, v_line);
                        elsif gravar_cenario = 2 then
                            hwrite(v_line, v_rgb24); writeline(file_DUETO, v_line);
                        elsif gravar_cenario = 3 then
                            hwrite(v_line, v_rgb24); writeline(file_QUARTETO, v_line);
                        end if;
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

        -- Cenario 1: Termo
        modo_jogo_tb <= 1; linha_atual_tb <= 3; cursor_atual_tb <= 2; vitorias_tb <= "0000";
        palavra_dig_tb <= (LETRA_P, LETRA_L, LETRA_A, LETRA_VAZIA, LETRA_VAZIA);

        hist_palavras_tb(0) <= (LETRA_J, LETRA_O, LETRA_G, LETRA_O, LETRA_S);
        hist_analises_tb(0)(0) <= (ANALISE_FALTANTE, ANALISE_DESLOCADA, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);

        hist_palavras_tb(1) <= (LETRA_C, LETRA_O, LETRA_I, LETRA_S, LETRA_A);
        hist_analises_tb(0)(1) <= (ANALISE_CORRETA, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_CORRETA);

        hist_palavras_tb(2) <= (LETRA_C, LETRA_L, LETRA_I, LETRA_M, LETRA_A);
        hist_analises_tb(0)(2) <= (ANALISE_CORRETA, ANALISE_CORRETA, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_CORRETA);

        wait for CLK_PERIOD * 1250;
        wait until falling_edge(vga_vsync_tb); gravar_cenario <= 1;
        wait until falling_edge(vga_vsync_tb); gravar_cenario <= 0;

        -- Cenario 2: Dueto
        modo_jogo_tb <= 2; linha_atual_tb <= 4; cursor_atual_tb <= 5; vitorias_tb <= "0001";
        hist_palavras_tb <= (others => (others => LETRA_VAZIA));
        hist_analises_tb <= (others => (others => (others => ANALISE_NULA)));
        palavra_dig_tb <= (LETRA_T, LETRA_R, LETRA_I, LETRA_G, LETRA_O);

        hist_palavras_tb(0) <= (LETRA_F, LETRA_O, LETRA_C, LETRA_O, LETRA_S);
        hist_analises_tb(0)(0) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(1)(0) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);

        hist_palavras_tb(1) <= (LETRA_P, LETRA_O, LETRA_R, LETRA_T, LETRA_A);
        hist_analises_tb(0)(1) <= (ANALISE_CORRETA, ANALISE_DESLOCADA, ANALISE_DESLOCADA, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(1)(1) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_DESLOCADA, ANALISE_FALTANTE, ANALISE_FALTANTE);

        hist_palavras_tb(2) <= (LETRA_P, LETRA_R, LETRA_A, LETRA_T, LETRA_O);
        hist_analises_tb(0)(2) <= (ANALISE_CORRETA, ANALISE_CORRETA, ANALISE_CORRETA, ANALISE_CORRETA, ANALISE_CORRETA);
        hist_analises_tb(1)(2) <= (ANALISE_FALTANTE, ANALISE_CORRETA, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_CORRETA);

        hist_palavras_tb(3) <= (LETRA_G, LETRA_R, LETRA_I, LETRA_P, LETRA_E);
        hist_analises_tb(1)(3) <= (ANALISE_DESLOCADA, ANALISE_CORRETA, ANALISE_CORRETA, ANALISE_FALTANTE, ANALISE_FALTANTE);

        wait for CLK_PERIOD * 1250;
        wait until falling_edge(vga_vsync_tb); gravar_cenario <= 2;
        wait until falling_edge(vga_vsync_tb); gravar_cenario <= 0;

        -- Cenario 3: Quarteto
        modo_jogo_tb <= 3; linha_atual_tb <= 9; cursor_atual_tb <= 0; vitorias_tb <= "1010";
        hist_palavras_tb <= (others => (others => LETRA_VAZIA));
        hist_analises_tb <= (others => (others => (others => ANALISE_NULA)));
        palavra_dig_tb <= (others => LETRA_VAZIA);

        hist_palavras_tb(0) <= (LETRA_P, LETRA_O, LETRA_R, LETRA_T, LETRA_A);
        hist_palavras_tb(1) <= (LETRA_D, LETRA_I, LETRA_S, LETRA_C, LETRA_O);
        hist_palavras_tb(2) <= (LETRA_M, LETRA_E, LETRA_L, LETRA_A, LETRA_O);
        hist_palavras_tb(3) <= (LETRA_F, LETRA_A, LETRA_L, LETRA_S, LETRA_A);
        hist_palavras_tb(4) <= (LETRA_L, LETRA_I, LETRA_M, LETRA_P, LETRA_O);
        hist_palavras_tb(5) <= (LETRA_S, LETRA_A, LETRA_L, LETRA_T, LETRA_O);
        hist_palavras_tb(6) <= (LETRA_B, LETRA_R, LETRA_U, LETRA_X, LETRA_A);
        hist_palavras_tb(7) <= (LETRA_C, LETRA_A, LETRA_M, LETRA_P, LETRA_O);
        hist_palavras_tb(8) <= (LETRA_N, LETRA_U, LETRA_V, LETRA_E, LETRA_M);

        hist_analises_tb(0)(0) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(1)(0) <= (ANALISE_FALTANTE, ANALISE_DESLOCADA, ANALISE_FALTANTE, ANALISE_CORRETA, ANALISE_FALTANTE);
        hist_analises_tb(2)(0) <= (ANALISE_DESLOCADA, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(3)(0) <= (ANALISE_DESLOCADA, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_DESLOCADA);

        hist_analises_tb(0)(1) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(1)(1) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_DESLOCADA, ANALISE_FALTANTE, ANALISE_CORRETA);
        hist_analises_tb(2)(1) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(3)(1) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_DESLOCADA, ANALISE_CORRETA);

        hist_analises_tb(0)(2) <= (ANALISE_DESLOCADA, ANALISE_DESLOCADA, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(1)(2) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_CORRETA, ANALISE_FALTANTE, ANALISE_CORRETA);
        hist_analises_tb(2)(2) <= (ANALISE_FALTANTE, ANALISE_DESLOCADA, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(3)(2) <= (ANALISE_CORRETA, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_CORRETA);

        hist_analises_tb(0)(3) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(1)(3) <= (ANALISE_FALTANTE, ANALISE_CORRETA, ANALISE_CORRETA, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(2)(3) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(3)(3) <= (ANALISE_FALTANTE, ANALISE_CORRETA, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);

        hist_analises_tb(0)(4) <= (ANALISE_DESLOCADA, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(1)(4) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_CORRETA);
        hist_analises_tb(2)(4) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(3)(4) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_CORRETA, ANALISE_CORRETA, ANALISE_CORRETA);

        hist_analises_tb(0)(5) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(1)(5) <= (ANALISE_CORRETA, ANALISE_CORRETA, ANALISE_CORRETA, ANALISE_CORRETA, ANALISE_CORRETA);
        hist_analises_tb(2)(5) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(3)(5) <= (ANALISE_FALTANTE, ANALISE_CORRETA, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_CORRETA);

        hist_analises_tb(0)(6) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_DESLOCADA, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(2)(6) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_DESLOCADA, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(3)(6) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);

        hist_analises_tb(0)(7) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_DESLOCADA, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(2)(7) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_FALTANTE);
        hist_analises_tb(3)(7) <= (ANALISE_CORRETA, ANALISE_CORRETA, ANALISE_CORRETA, ANALISE_CORRETA, ANALISE_CORRETA);

        hist_analises_tb(0)(8) <= (ANALISE_CORRETA, ANALISE_CORRETA, ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_DESLOCADA);
        hist_analises_tb(2)(8) <= (ANALISE_FALTANTE, ANALISE_FALTANTE, ANALISE_DESLOCADA, ANALISE_FALTANTE, ANALISE_FALTANTE);

        wait for CLK_PERIOD * 1250;
        wait until falling_edge(vga_vsync_tb); gravar_cenario <= 3;
        wait until falling_edge(vga_vsync_tb); gravar_cenario <= 0;

        assert false report "Arquivos rgb_termo.txt, rgb_dueto.txt e rgb_quarteto.txt gerados." severity failure;
    end process;

end sim;
