----------------------------------------------------------------------------------
-- MODULO: Top Level (Termo FPGA)
-- Descricao: Modulo topo de hierarquia. Faz a interligacao estrutural
-- entre o driver do Teclado PS/2, o Controlador Geral do Jogo, o Montador
-- da Matriz de Tela e o Controlador VGA.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.termo_pkg.all;

entity Top_Level_Termo is
    Port (
        -- Pinos Fisicos da Spartan-3AN
        clk_50mhz : in  std_logic;
        rst_btn   : in  std_logic;

        -- Conector PS/2 (Teclado)
        ps2_clk   : in  std_logic;
        ps2_data  : in  std_logic;

        -- Conector VGA (Monitor)
        vga_hsync : out std_logic;
        vga_vsync : out std_logic;
        vga_r     : out std_logic_vector(3 downto 0);
        vga_g     : out std_logic_vector(3 downto 0);
        vga_b     : out std_logic_vector(3 downto 0)
    );
end Top_Level_Termo;

architecture Estrutural of Top_Level_Termo is

    -- =========================================================================
    -- 1. DECLARACAO DOS COMPONENTES PRINCIPAIS
    -- =========================================================================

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

    -- =========================================================================
    -- 2. SINAIS INTERNOS DE INTERCONEXAO
    -- =========================================================================

    -- Fios do Teclado -> Maestro
    signal fio_letra        : tipo_letra;
    signal fio_controles    : tipo_controles_teclado;
    signal fio_tecla_valida : std_logic;

    -- Fios do Maestro -> Montador de Tela
    signal fio_modo_jogo    : integer range 1 to 3;
    signal fio_linha_atual  : integer range 0 to 9;
    signal fio_cursor       : integer range 0 to 5;
    signal fio_palavra_dig  : tipo_palavra;
    signal fio_hist_pal     : tipo_historico_palavras;
    signal fio_hist_ana     : tipo_vetor_historico_analises;
    signal fio_vitorias     : std_logic_vector(3 downto 0);

    -- Fios de Status (Vitoria/Derrota)
    signal fio_venceu       : std_logic;
    signal fio_perdeu       : std_logic;

    -- Fio do Montador -> Renderizador VGA
    signal fio_matriz_tela  : tipo_grade_jogo;

begin

    -- =========================================================================
    -- 3. INSTANCIACAO E MAPEAMENTO DE PORTAS
    -- =========================================================================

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
        tecla_valida      => fio_tecla_valida,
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