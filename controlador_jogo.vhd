----------------------------------------------------------------------------------
-- MODULO: Controlador Geral do Jogo
-- Descricao: Gerencia a mudanca de modos, os resets do sistema, a FSM de
-- inicializacao (que busca 4 palavras aleatorias unicas na ROM) e
-- interliga os subsistemas (Motor, Interface, RNG e Banco de Palavras).
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.termo_pkg.all;

entity Controlador_Geral_Jogo is
    Port (
        clk               : in  std_logic;
        rst_fisico        : in  std_logic;

        -- Entradas do Modulo de Teclado
        letra_in          : in  tipo_letra;
        controles_in      : in  tipo_controles_teclado;
        tecla_valida      : in  std_logic;

        -- Saidas para o Gerador VGA (Monitor) e Top Level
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
end Controlador_Geral_Jogo;

architecture Comportamento of Controlador_Geral_Jogo is

    -- =========================================================================
    -- 1. DECLARACAO DOS SUBMODULOS
    -- =========================================================================
    component Gerador_Aleatorio
        Port (
            clk             : in  std_logic;
            gerar           : in  std_logic;
            numero_sorteado : out std_logic_vector(BITS_ENDERECO - 1 downto 0)
        );
    end component;

    component Banco_Palavras
        Port (
            clk                  : in  std_logic;
            endereco_requisitado : in  std_logic_vector(BITS_ENDERECO - 1 downto 0);
            palavra_encontrada   : out tipo_palavra
        );
    end component;

    component Interface_Digitacao
        Port (
            clk             : in  std_logic;
            rst             : in  std_logic;
            letra_in        : in  tipo_letra;
            controles_in    : in  tipo_controles_teclado;
            tecla_valida    : in  std_logic;
            palavra_out     : out tipo_palavra;
            cursor_out      : out integer range 0 to 5;
            confirmar_chute : out std_logic
        );
    end component;

    component Motor_Jogo
        Port (
            clk             : in  std_logic;
            reset           : in  std_logic;
            modo_jogo       : in  integer range 1 to 3;
            vetor_alvos     : in  tipo_vetor_alvos;
            chute_atual     : in  tipo_palavra;
            confirmar_chute : in  std_logic;
            linha_atual_out : out integer range 0 to 9;
            hist_palavras   : out tipo_historico_palavras;
            hist_analises   : out tipo_vetor_historico_analises;
            vitorias_out    : out std_logic_vector(3 downto 0);
            jogo_vencido    : out std_logic;
            jogo_perdido    : out std_logic
        );
    end component;

    -- =========================================================================
    -- 2. SINAIS INTERNOS DE CONEXAO
    -- =========================================================================
    type estado_ctrl_t is (
        REINICIA, SORTEIA_1, SORTEIA_2, SORTEIA_3, SORTEIA_4,
        BUSCA_1, BUSCA_2, BUSCA_3, BUSCA_4, SALVA_4, JOGANDO
    );
    signal estado_atual          : estado_ctrl_t := REINICIA;

    signal modo_atual            : integer range 1 to 3 := 1;
    signal rst_subsistemas       : std_logic := '1';

    signal gatilho_rng           : std_logic := '0';
    signal s_numero_rng          : std_logic_vector(BITS_ENDERECO - 1 downto 0);
    signal s_endereco_rom        : std_logic_vector(BITS_ENDERECO - 1 downto 0);
    signal s_palavra_rom         : tipo_palavra;
    signal alvos_sorteados       : tipo_vetor_alvos;

    signal end_1, end_2          : std_logic_vector(BITS_ENDERECO - 1 downto 0);
    signal end_3, end_4          : std_logic_vector(BITS_ENDERECO - 1 downto 0);
    signal chute_conectado       : tipo_palavra;
    signal enter_conectado       : std_logic;
    signal tecla_valida_filtrada : std_logic;

begin

    modo_jogo_out         <= modo_atual;
    tecla_valida_filtrada <= tecla_valida when (estado_atual = JOGANDO) else '0';

    -- =========================================================================
    -- 3. INSTANCIACAO FISICA DOS SUBSISTEMAS
    -- =========================================================================
    INST_RNG: Gerador_Aleatorio port map (
        clk             => clk,
        gerar           => gatilho_rng,
        numero_sorteado => s_numero_rng
    );

    INST_ROM: Banco_Palavras port map (
        clk                  => clk,
        endereco_requisitado => s_endereco_rom,
        palavra_encontrada   => s_palavra_rom
    );

    INST_INTERFACE: Interface_Digitacao port map (
        clk             => clk,
        rst             => rst_subsistemas,
        letra_in        => letra_in,
        controles_in    => controles_in,
        tecla_valida    => tecla_valida_filtrada,
        palavra_out     => chute_conectado,
        cursor_out      => cursor_out,
        confirmar_chute => enter_conectado
    );
    palavra_digitando <= chute_conectado;

    INST_MOTOR: Motor_Jogo port map (
        clk             => clk,
        reset           => rst_subsistemas,
        modo_jogo       => modo_atual,
        vetor_alvos     => alvos_sorteados,
        chute_atual     => chute_conectado,
        confirmar_chute => enter_conectado,
        linha_atual_out => linha_atual_out,
        hist_palavras   => hist_palavras,
        hist_analises   => hist_analises,
        vitorias_out    => vitorias_out,
        jogo_vencido    => jogo_vencido,
        jogo_perdido    => jogo_perdido
    );

    -- =========================================================================
    -- 4. MAQUINA DE ESTADOS DO CONTROLADOR
    -- =========================================================================
    process(clk, rst_fisico)
    begin
        if rst_fisico = '1' then
            estado_atual    <= REINICIA;
            modo_atual      <= 1;
            rst_subsistemas <= '1';

        elsif rising_edge(clk) then
            case estado_atual is
                when REINICIA =>
                    rst_subsistemas <= '1';
                    gatilho_rng     <= '1';
                    estado_atual    <= SORTEIA_1;

                when SORTEIA_1 =>
                    if to_integer(unsigned(s_numero_rng)) <= MAX_IDX_PALAVRAS then
                        end_1        <= s_numero_rng;
                        estado_atual <= SORTEIA_2;
                    end if;

                when SORTEIA_2 =>
                    if (s_numero_rng /= end_1) and
                       (to_integer(unsigned(s_numero_rng)) <= MAX_IDX_PALAVRAS) then
                        end_2        <= s_numero_rng;
                        estado_atual <= SORTEIA_3;
                    end if;

                when SORTEIA_3 =>
                    if (s_numero_rng /= end_1) and (s_numero_rng /= end_2) and
                       (to_integer(unsigned(s_numero_rng)) <= MAX_IDX_PALAVRAS) then
                        end_3        <= s_numero_rng;
                        estado_atual <= SORTEIA_4;
                    end if;

                when SORTEIA_4 =>
                    if (s_numero_rng /= end_1) and (s_numero_rng /= end_2) and
                       (s_numero_rng /= end_3) and
                       (to_integer(unsigned(s_numero_rng)) <= MAX_IDX_PALAVRAS) then
                        end_4          <= s_numero_rng;
                        gatilho_rng    <= '0';
                        s_endereco_rom <= end_1;
                        estado_atual   <= BUSCA_1;
                    end if;

                -- PIPELINE DE LEITURA DA BRAM (1 CLOCK DE LATÊNCIA)
                when BUSCA_1 =>
                    s_endereco_rom <= end_2;
                    estado_atual   <= BUSCA_2;

                when BUSCA_2 =>
                    alvos_sorteados(0) <= s_palavra_rom;
                    s_endereco_rom     <= end_3;
                    estado_atual       <= BUSCA_3;

                when BUSCA_3 =>
                    alvos_sorteados(1) <= s_palavra_rom;
                    s_endereco_rom     <= end_4;
                    estado_atual       <= BUSCA_4;

                when BUSCA_4 =>
                    alvos_sorteados(2) <= s_palavra_rom;
                    estado_atual       <= SALVA_4;

                when SALVA_4 =>
                    alvos_sorteados(3) <= s_palavra_rom;
                    rst_subsistemas    <= '0';
                    estado_atual       <= JOGANDO;

                when JOGANDO =>
                    if tecla_valida = '1' then
                        if controles_in.esc = '1' then
                            estado_atual <= REINICIA;
                        elsif controles_in.modo_1 = '1' then
                            modo_atual   <= 1;
                            estado_atual <= REINICIA;
                        elsif controles_in.modo_2 = '1' then
                            modo_atual   <= 2;
                            estado_atual <= REINICIA;
                        elsif controles_in.modo_3 = '1' then
                            modo_atual   <= 3;
                            estado_atual <= REINICIA;
                        end if;
                    end if;
            end case;
        end if;
    end process;

end Comportamento;