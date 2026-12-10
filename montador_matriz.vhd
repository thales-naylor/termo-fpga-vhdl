----------------------------------------------------------------------------------
-- MODULO: Montador de Matriz de Tela (FSM Sequencial)
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.termo_pkg.all;

entity Montador_Matriz is
    Port (
        clk             : in  std_logic;
        rst             : in  std_logic;
        
        -- Estado atual do Jogo (Sinais vindos do Controlador/Motor)
        modo_jogo       : in  integer range 1 to 3;
        linha_atual     : in  integer range 0 to 9;
        cursor_atual    : in  integer range 0 to 5;
        palavra_dig     : in  tipo_palavra;
        hist_palavras   : in  tipo_historico_palavras;
        hist_analises   : in  tipo_vetor_historico_analises;
        vitorias_in     : in  std_logic_vector(3 downto 0); -- Flags de vitoria dos tabuleiros vindas do motor
        
        matriz_tela_out : out tipo_grade_jogo
    );
end Montador_Matriz;

architecture Comportamento of Montador_Matriz is
    type tipo_estado_montador is (INICIO_VARREDURA, PROCESSA_CELULA, FIM_VARREDURA);
    signal estado_atual : tipo_estado_montador := INICIO_VARREDURA;

    signal varredura_linha  : integer range 0 to 29 := 0;
    signal varredura_coluna : integer range 0 to 39 := 0;

    signal memoria_tela : tipo_grade_jogo := (others => (others => PALETA_TITULO & LETRA_VAZIA));

begin
    matriz_tela_out <= memoria_tela;

    process(clk)
        variable pertence_ao_tabuleiro : boolean;
        variable indice_tabuleiro      : integer range 0 to 3;
        variable indice_letra          : integer range 0 to 4;
        variable indice_tentativa      : integer range 0 to 8;
        variable cor_da_analise        : tipo_estado_letra;
        variable celula_calculada      : tipo_celula_tela;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                estado_atual     <= INICIO_VARREDURA;
                varredura_linha  <= 0;
                varredura_coluna <= 0;
            else
                case estado_atual is
                    when INICIO_VARREDURA =>
                        varredura_linha  <= 0;
                        varredura_coluna <= 0;
                        estado_atual     <= PROCESSA_CELULA;

                    when PROCESSA_CELULA =>
                        celula_calculada      := PALETA_TITULO & LETRA_VAZIA;
                        pertence_ao_tabuleiro := false;
                        indice_tabuleiro      := 0;
                        indice_letra          := 0;

                        --  TABULEIROS (Mapeamento Simétrico)
                        if (modo_jogo = 1 and varredura_linha <= 5) or
                           (modo_jogo = 2 and varredura_linha <= 6) or
                           (modo_jogo = 3 and varredura_linha <= 8) then

                            indice_tentativa := varredura_linha;

                            if modo_jogo = 1 then
                                -- 1 Tabuleiro Centralizado
                                if varredura_coluna >= 13 and varredura_coluna <= 17 then
                                    pertence_ao_tabuleiro := true;
                                    indice_tabuleiro      := 0;
                                    indice_letra          := varredura_coluna - 13;
                                end if;

                            elsif modo_jogo = 2 then
                                -- 2 Tabuleiros Simétricos no Centro
                                if varredura_coluna >= 8 and varredura_coluna <= 12 then
                                    pertence_ao_tabuleiro := true;
                                    indice_tabuleiro      := 0;
                                    indice_letra          := varredura_coluna - 8;
                                elsif varredura_coluna >= 18 and varredura_coluna <= 22 then
                                    pertence_ao_tabuleiro := true;
                                    indice_tabuleiro      := 1;
                                    indice_letra          := varredura_coluna - 18;
                                end if;

                            elsif modo_jogo = 3 then
                                -- 4 Tabuleiros Igualmente Espaçados
                                if varredura_coluna >= 0 and varredura_coluna <= 4 then
                                    pertence_ao_tabuleiro := true;
                                    indice_tabuleiro      := 0;
                                    indice_letra          := varredura_coluna - 0;
                                elsif varredura_coluna >= 9 and varredura_coluna <= 13 then
                                    pertence_ao_tabuleiro := true;
                                    indice_tabuleiro      := 1;
                                    indice_letra          := varredura_coluna - 9;
                                elsif varredura_coluna >= 18 and varredura_coluna <= 22 then
                                    pertence_ao_tabuleiro := true;
                                    indice_tabuleiro      := 2;
                                    indice_letra          := varredura_coluna - 18;
                                elsif varredura_coluna >= 27 and varredura_coluna <= 31 then
                                    pertence_ao_tabuleiro := true;
                                    indice_tabuleiro      := 3;
                                    indice_letra          := varredura_coluna - 27;
                                end if;
                            end if;

                            if pertence_ao_tabuleiro then
                                if indice_tentativa < linha_atual then
                                    cor_da_analise := hist_analises(indice_tabuleiro * 9 + indice_tentativa)(indice_letra);
                                    if cor_da_analise = ANALISE_NULA then
                                        celula_calculada := PALETA_BLOQUEADO & LETRA_VAZIA;
                                    else
                                        celula_calculada := '0' & cor_da_analise & hist_palavras(indice_tentativa)(indice_letra);
                                    end if;
                                    
                                elsif indice_tentativa = linha_atual then
                                    -- Bloqueia a linha se o tabuleiro ja foi vencido
                                    if vitorias_in(indice_tabuleiro) = '1' then
                                        celula_calculada := PALETA_BLOQUEADO & LETRA_VAZIA;
                                    else
                                        if cursor_atual = indice_letra then
                                            celula_calculada := PALETA_CURSOR & palavra_dig(indice_letra);
                                        else
                                            celula_calculada := PALETA_DIGITANDO & palavra_dig(indice_letra);
                                        end if;
                                    end if;
                                    
                                else
                                    celula_calculada := PALETA_BLOQUEADO & LETRA_VAZIA;
                                end if;
                            end if;
                        end if;

                        memoria_tela(varredura_linha, varredura_coluna) <= celula_calculada;

                        if varredura_coluna = 31 then
                            varredura_coluna <= 0;
                            if varredura_linha = 8 then
                                estado_atual <= FIM_VARREDURA;
                            else
                                varredura_linha <= varredura_linha + 1;
                            end if;
                        else
                            varredura_coluna <= varredura_coluna + 1;
                        end if;

                    when FIM_VARREDURA =>
                        estado_atual <= INICIO_VARREDURA;
                end case;
            end if;
        end if;
    end process;
end Comportamento;