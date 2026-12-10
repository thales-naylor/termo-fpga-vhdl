----------------------------------------------------------------------------------
-- MODULO: Analista Termo (Maquina de Estados)
-- Descricao: Recebe a palavra digitada e a palavra-alvo, realizando a comparacao
-- logica de letras corretas, deslocadas e faltantes com tratamento de repeticoes.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.termo_pkg.all;

entity Analista_Termo is
    Port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        iniciar   : in  std_logic;                -- Sinal que dispara a analise (ex: tecla Enter)
        chute     : in  tipo_palavra;             -- Palavra digitada pelo jogador
        alvo      : in  tipo_palavra;             -- Palavra secreta sorteada
        cores_out : out tipo_analise_palavra;     -- Resultado final da analise (vetor de estados)
        pronto    : out std_logic                 -- Flag de conclusao ('1' quando a analise termina)
    );
end Analista_Termo;

architecture Comportamento of Analista_Termo is

    -- Definicao dos estados da Maquina de Estados (FSM)
    type estado_t is (ESPERA, AVALIA_VERDES, AVALIA_AMARELOS, FIM);
    signal estado_atual : estado_t;

    -- Registradores internos para retencao dos dados de entrada
    signal reg_chute  : tipo_palavra;
    signal reg_alvo   : tipo_palavra;
    signal reg_cores  : tipo_analise_palavra;

    -- Vetor de flags que indica quais letras do alvo ja foram consumidas (1 = gasta, 0 = livre)
    signal alvo_usado : std_logic_vector(4 downto 0);

    -- Contador para iterar sequencialmente pelas letras do chute na fase dos amarelos
    signal idx_amarelo : integer range 0 to 4;

begin

    process(clk, rst)
    begin
        -- Reset assincrono: zera os sinais de controle e limpa os registradores
        if rst = '1' then
            estado_atual <= ESPERA;
            pronto       <= '0';
            alvo_usado   <= (others => '0');
            idx_amarelo  <= 0;
            for i in 0 to 4 loop
                reg_cores(i) <= ANALISE_FALTANTE;
            end loop;

        -- Execucao sincrona: avalia as transicoes a cada borda de subida do clock
        elsif rising_edge(clk) then
            case estado_atual is

                -- ESTADO 0: Aguarda o gatilho de inicio da analise
                when ESPERA =>
                    pronto      <= '0';
                    idx_amarelo <= 0;

                    if iniciar = '1' then
                        -- Congela os dados nas entradas para garantir estabilidade durante a FSM
                        reg_chute  <= chute;
                        reg_alvo   <= alvo;
                        alvo_usado <= (others => '0');
                        for i in 0 to 4 loop
                            reg_cores(i) <= ANALISE_FALTANTE;
                        end loop;
                        estado_atual <= AVALIA_VERDES;
                    end if;

                -- ESTADO 1: Verificacao de letras na posicao correta (1 ciclo de clock)
                when AVALIA_VERDES =>
                    for i in 0 to 4 loop
                        if reg_chute(i) = reg_alvo(i) then
                            reg_cores(i)  <= ANALISE_CORRETA;
                            alvo_usado(i) <= '1'; -- Marca a letra especifica do alvo como consumida
                        else
                            alvo_usado(i) <= '0';
                        end if;
                    end loop;

                    estado_atual <= AVALIA_AMARELOS;

                -- ESTADO 2: Verificacao de letras deslocadas (sequencial / 5 ciclos de clock)
                when AVALIA_AMARELOS =>
                    -- Pula a avaliacao se a letra atual ja foi marcada como correta (Verde)
                    if reg_cores(idx_amarelo) = ANALISE_FALTANTE then
                        -- Varre a palavra-alvo buscando a mesma letra em outra posicao
                        for j in 0 to 4 loop
                            if (reg_chute(idx_amarelo) = reg_alvo(j)) and (alvo_usado(j) = '0') then
                                reg_cores(idx_amarelo) <= ANALISE_DESLOCADA;
                                alvo_usado(j)          <= '1'; -- Evita duplicidade na contagem
                                exit;
                            end if;
                        end loop;
                    end if;

                    -- Controle do laco: avanca o indice ou encerra a iteracao
                    if idx_amarelo = 4 then
                        estado_atual <= FIM;
                    else
                        idx_amarelo <= idx_amarelo + 1;
                    end if;

                -- ESTADO 3: Atualiza as saidas e sinaliza conclusao para o Motor do Jogo
                when FIM =>
                    cores_out <= reg_cores;
                    pronto    <= '1';

                    -- Aguarda o rebaixamento do sinal de iniciar para evitar loops indesejados
                    if iniciar = '0' then
                        estado_atual <= ESPERA;
                    end if;

            end case;
        end if;
    end process;

end Comportamento;