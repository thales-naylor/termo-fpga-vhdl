----------------------------------------------------------------------------------
-- MÓDULO: Motor do Jogo (Lógica Central)
-- Descrição: Orquestra a partida de Termo. Instancia múltiplos Analistas e
-- utiliza uma Máquina de Estados interna para gerenciar o handshake (sinais de
-- iniciar e pronto) com o processamento sequencial das regras do jogo.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.termo_pkg.all;

entity Motor_Jogo is
    Port (
        clk               : in  std_logic;
        reset             : in  std_logic;

        -- Configuração da Partida
        modo_jogo         : in  integer range 1 to 3;
        vetor_alvos       : in  tipo_vetor_alvos;

        -- Interface de Entrada do Chute
        chute_atual       : in  tipo_palavra;
        confirmar_chute   : in  std_logic; -- Pulso de 1 clock (Enter pressionado)

        -- Interfaces de Saída (Estado do Jogo)
        linha_atual_out   : out integer range 0 to 9;
        hist_palavras     : out tipo_historico_palavras;
        hist_analises     : out tipo_vetor_historico_analises;
        vitorias_out      : out std_logic_vector(3 downto 0);
        jogo_vencido      : out std_logic;
        jogo_perdido      : out std_logic
    );
end Motor_Jogo;

architecture Comportamento of Motor_Jogo is

    component Analista_Termo
        Port (
            clk       : in  std_logic;
            rst       : in  std_logic;
            iniciar   : in  std_logic;
            chute     : in  tipo_palavra;
            alvo      : in  tipo_palavra;
            cores_out : out tipo_analise_palavra;
            pronto    : out std_logic
        );
    end component;

    type estado_motor_t is (AGUARDA_CHUTE, ESPERA_ANALISTAS, AVALIA_TURNO, FIM_JOGO);
    signal estado_atual      : estado_motor_t := AGUARDA_CHUTE;

    signal limite_tentativas : integer range 6 to 9;
    signal num_tabuleiros    : integer range 1 to 4;
    signal mascara_vitoria   : std_logic_vector(3 downto 0);

    signal linha_interna     : integer range 0 to 9 := 0;
    signal reg_vitorias      : std_logic_vector(3 downto 0) := "0000";

    -- Barramentos de Controle para os múltiplos Analistas
    type tipo_res_analistas is array (0 to 3) of tipo_analise_palavra;
    signal iniciar_analistas : std_logic_vector(3 downto 0) := "0000";
    signal pronto_analistas  : std_logic_vector(3 downto 0);
    signal res_analistas     : tipo_res_analistas;

    -- Memórias do jogo
    signal reg_hist_pal      : tipo_historico_palavras := (others => (others => LETRA_VAZIA));
    signal reg_hist_ana      : tipo_vetor_historico_analises := (others => (others => ANALISE_NULA));

begin

    linha_atual_out <= linha_interna;
    hist_palavras   <= reg_hist_pal;
    hist_analises   <= reg_hist_ana;
    vitorias_out    <= reg_vitorias;

    -- Multiplexador de Configuração baseado no Modo
    process(modo_jogo)
    begin
        case modo_jogo is
            when 1      => limite_tentativas <= 6; num_tabuleiros <= 1; mascara_vitoria <= "0001";
            when 2      => limite_tentativas <= 7; num_tabuleiros <= 2; mascara_vitoria <= "0011";
            when 3      => limite_tentativas <= 9; num_tabuleiros <= 4; mascara_vitoria <= "1111";
            when others => limite_tentativas <= 6; num_tabuleiros <= 1; mascara_vitoria <= "0001";
        end case;
    end process;

    -- Instanciação dos 4 Analistas Físicos
    GERACAO_ANALISTAS: for i in 0 to 3 generate
        instancia: Analista_Termo
            port map (
                clk       => clk,
                rst       => reset,
                iniciar   => iniciar_analistas(i),
                chute     => chute_atual,
                alvo      => vetor_alvos(i),
                cores_out => res_analistas(i),
                pronto    => pronto_analistas(i)
            );
    end generate;

    -- Processo Sequencial: Máquina de Estados do Motor
    process(clk, reset)
    begin
        if reset = '1' then
            estado_atual      <= AGUARDA_CHUTE;
            linha_interna     <= 0;
            reg_vitorias      <= "0000";
            iniciar_analistas <= "0000";
            jogo_vencido      <= '0';
            jogo_perdido      <= '0';
            reg_hist_pal      <= (others => (others => LETRA_VAZIA));
            reg_hist_ana      <= (others => (others => ANALISE_NULA));

        elsif rising_edge(clk) then
            case estado_atual is

                -- ESTADO 1: Fica em repouso até o jogador apertar Enter
                when AGUARDA_CHUTE =>
                    if confirmar_chute = '1' and linha_interna < limite_tentativas then
                        -- Registra a palavra digitada no histórico único
                        reg_hist_pal(linha_interna) <= chute_atual;

                        -- Dispara apenas os analistas dos tabuleiros ativos que ainda não venceram
                        for j in 0 to 3 loop
                            if j < num_tabuleiros and reg_vitorias(j) = '0' then
                                iniciar_analistas(j) <= '1';
                            end if;
                        end loop;

                        estado_atual <= ESPERA_ANALISTAS;
                    end if;

                -- ESTADO 2: Pausa o motor esperando as flags 'pronto' dos submódulos
                when ESPERA_ANALISTAS =>
                    if iniciar_analistas = pronto_analistas then
                        for j in 0 to 3 loop
                            if iniciar_analistas(j) = '1' then
                                reg_hist_ana(j * 9 + linha_interna) <= res_analistas(j);

                                if res_analistas(j) = ANALISE_VITORIA then
                                    reg_vitorias(j) <= '1';
                                end if;
                            end if;
                        end loop;

                        iniciar_analistas <= "0000";
                        estado_atual      <= AVALIA_TURNO;
                    end if;

                -- ESTADO 3: Checa se o jogo acabou ou avança a linha
                when AVALIA_TURNO =>
                    linha_interna <= linha_interna + 1;

                    if reg_vitorias = mascara_vitoria then
                        jogo_vencido <= '1';
                        estado_atual <= FIM_JOGO;
                    elsif linha_interna = limite_tentativas - 1 then
                        jogo_perdido <= '1';
                        estado_atual <= FIM_JOGO;
                    else
                        estado_atual <= AGUARDA_CHUTE;
                    end if;

                -- ESTADO 4: Trava o jogo até o sinal de reset ser ativado
                when FIM_JOGO =>
                    null;

            end case;
        end if;
    end process;

end Comportamento;