----------------------------------------------------------------------------------
-- MODULO: Top Level (Termo FPGA + Modulo de Estatisticas)
-- Alterna a janela de estatisticas com TAB ou tecla '4'.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.termo_pkg.all;
use work.estatisticas_pkg.all;

entity Top_Level_Termo is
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
end Top_Level_Termo;

architecture Estrutural of Top_Level_Termo is

    component Interface_Teclado
        Port (
            clk           : in  std_logic;
            reset         : in  std_logic;
            ps2_clk       : in  std_logic;
            ps2_dados     : in  std_logic;
            letra_out     : out tipo_letra;
            controles_out : out tipo_controles_teclado;
            tecla_valida  : out std_logic
        );
    end component;

    component Controlador_Geral_Jogo
        Port (
            clk               : in  std_logic;
            rst_fisico        : in  std_logic;
            letra_in          : in  tipo_letra;
            controles_in      : in  tipo_controles_teclado;
            tecla_valida      : in  std_logic;
            modo_jogo_out     : out integer range 1 to 3;
            linha_atual_out   : out integer range 0 to 9;
            cursor_out        : out integer range 0 to 5;
            palavra_digitando : out tipo_palavra;
            hist_palavras     : out tipo_historico_palavras;
            hist_analises     : out tipo_vetor_historico_analises;
            vitorias_out      : out std_logic_vector(3 downto 0);
            jogo_vencido      : out std_logic;
            jogo_perdido      : out std_logic
        );
    end component;

    component estatisticas
        Port (
            clk              : in  std_logic;
            rst              : in  std_logic;
            flag_vitoria     : in  std_logic;
            flag_derrota     : in  std_logic;
            modo_jogo        : in  integer range 1 to 3;
            tentativa_atual  : in  integer range 0 to 9;
            out_termo        : out array_termo_t;
            out_dueto        : out array_dueto_t;
            out_quarteto     : out array_quarteto_t;
            max_termo_out    : out tipo_contador_stats;
            max_dueto_out    : out tipo_contador_stats;
            max_quarteto_out : out tipo_contador_stats
        );
    end component;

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
            mostrar_stats   : in  std_logic;
            stats_termo     : in  array_termo_t;
            stats_dueto     : in  array_dueto_t;
            stats_quarteto  : in  array_quarteto_t;
            max_termo_in    : in  tipo_contador_stats;
            max_dueto_in    : in  tipo_contador_stats;
            max_quarteto_in : in  tipo_contador_stats;
            matriz_tela_out : out tipo_grade_jogo
        );
    end component;

    component Controlador_VGA
        Port (
            clk         : in  std_logic;
            rst         : in  std_logic;
            matriz_tela : in  tipo_grade_jogo;
            vga_hsync   : out std_logic;
            vga_vsync   : out std_logic;
            vga_r       : out std_logic_vector(3 downto 0);
            vga_g       : out std_logic_vector(3 downto 0);
            vga_b       : out std_logic_vector(3 downto 0)
        );
    end component;

    signal fio_letra        : tipo_letra;
    signal fio_controles    : tipo_controles_teclado;
    signal fio_tecla_valida : std_logic;
    signal fio_tecla_jogo   : std_logic;

    signal fio_modo_jogo    : integer range 1 to 3;
    signal fio_linha_atual  : integer range 0 to 9;
    signal fio_cursor       : integer range 0 to 5;
    signal fio_palavra_dig  : tipo_palavra;
    signal fio_hist_pal     : tipo_historico_palavras;
    signal fio_hist_ana     : tipo_vetor_historico_analises;
    signal fio_vitorias     : std_logic_vector(3 downto 0);
    signal fio_venceu       : std_logic;
    signal fio_perdeu       : std_logic;

    signal reg_mostrar_stats : std_logic := '0';
    signal fio_fim_jogo      : std_logic;
    signal fio_fim_jogo_ant  : std_logic := '0';
    signal fio_stats_termo   : array_termo_t;
    signal fio_stats_dueto   : array_dueto_t;
    signal fio_stats_quart   : array_quarteto_t;
    signal fio_max_termo     : tipo_contador_stats;
    signal fio_max_dueto     : tipo_contador_stats;
    signal fio_max_quart     : tipo_contador_stats;

    signal fio_matriz_tela  : tipo_grade_jogo;

begin

    fio_fim_jogo <= fio_venceu or fio_perdeu;

    -- Abre automaticamente ao fim da partida (vitoria ou derrota);
    -- alterna com TAB ou '4' e fecha ao reiniciar (ESC) ou trocar de modo (1/2/3)
    process(clk_50mhz, rst_btn)
    begin
        if rst_btn = '1' then
            reg_mostrar_stats <= '0';
            fio_fim_jogo_ant  <= '0';
        elsif rising_edge(clk_50mhz) then
            fio_fim_jogo_ant <= fio_fim_jogo;

            if fio_fim_jogo = '1' and fio_fim_jogo_ant = '0' then
                reg_mostrar_stats <= '1';
            elsif fio_tecla_valida = '1' then
                if fio_controles.stats = '1' then
                    reg_mostrar_stats <= not reg_mostrar_stats;
                elsif fio_controles.esc    = '1' or
                      fio_controles.modo_1 = '1' or
                      fio_controles.modo_2 = '1' or
                      fio_controles.modo_3 = '1' then
                    reg_mostrar_stats <= '0';
                end if;
            end if;
        end if;
    end process;

    -- Enquanto a janela de estatisticas estiver aberta, bloqueia digitacao no tabuleiro
    -- (mas permite trocar modo 1/2/3 ou reiniciar com ESC)
    fio_tecla_jogo <= fio_tecla_valida
                      when (reg_mostrar_stats = '0' or
                            fio_controles.modo_1 = '1' or
                            fio_controles.modo_2 = '1' or
                            fio_controles.modo_3 = '1' or
                            fio_controles.esc    = '1')
                      else '0';

    INST_TECLADO: Interface_Teclado port map (
        clk           => clk_50mhz,
        reset         => rst_btn,
        ps2_clk       => ps2_clk,
        ps2_dados     => ps2_data,
        letra_out     => fio_letra,
        controles_out => fio_controles,
        tecla_valida  => fio_tecla_valida
    );

    INST_MAESTRO: Controlador_Geral_Jogo port map (
        clk               => clk_50mhz,
        rst_fisico        => rst_btn,
        letra_in          => fio_letra,
        controles_in      => fio_controles,
        tecla_valida      => fio_tecla_jogo,
        modo_jogo_out     => fio_modo_jogo,
        linha_atual_out   => fio_linha_atual,
        cursor_out        => fio_cursor,
        palavra_digitando => fio_palavra_dig,
        hist_palavras     => fio_hist_pal,
        hist_analises     => fio_hist_ana,
        vitorias_out      => fio_vitorias,
        jogo_vencido      => fio_venceu,
        jogo_perdido      => fio_perdeu
    );

    -- Reset ligado APENAS ao rst_btn fisico para preservar estatisticas entre partidas
    INST_ESTATISTICAS: estatisticas port map (
        clk              => clk_50mhz,
        rst              => rst_btn,
        flag_vitoria     => fio_venceu,
        flag_derrota     => fio_perdeu,
        modo_jogo        => fio_modo_jogo,
        tentativa_atual  => fio_linha_atual,
        out_termo        => fio_stats_termo,
        out_dueto        => fio_stats_dueto,
        out_quarteto     => fio_stats_quart,
        max_termo_out    => fio_max_termo,
        max_dueto_out    => fio_max_dueto,
        max_quarteto_out => fio_max_quart
    );

    INST_MONTADOR: Montador_Matriz port map (
        clk             => clk_50mhz,
        rst             => rst_btn,
        modo_jogo       => fio_modo_jogo,
        linha_atual     => fio_linha_atual,
        cursor_atual    => fio_cursor,
        palavra_dig     => fio_palavra_dig,
        hist_palavras   => fio_hist_pal,
        hist_analises   => fio_hist_ana,
        vitorias_in     => fio_vitorias,
        mostrar_stats   => reg_mostrar_stats,
        stats_termo     => fio_stats_termo,
        stats_dueto     => fio_stats_dueto,
        stats_quarteto  => fio_stats_quart,
        max_termo_in    => fio_max_termo,
        max_dueto_in    => fio_max_dueto,
        max_quarteto_in => fio_max_quart,
        matriz_tela_out => fio_matriz_tela
    );

    INST_VGA: Controlador_VGA port map (
        clk         => clk_50mhz,
        rst         => rst_btn,
        matriz_tela => fio_matriz_tela,
        vga_hsync   => vga_hsync,
        vga_vsync   => vga_vsync,
        vga_r       => vga_r,
        vga_g       => vga_g,
        vga_b       => vga_b
    );

end Estrutural;
