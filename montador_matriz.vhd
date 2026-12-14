----------------------------------------------------------------------------------
-- MODULO: Montador de Matriz de Tela (Grade 11x32 + Janela Central de Estatisticas)
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.termo_pkg.all;
use work.estatisticas_pkg.all;

entity Montador_Matriz is
    Port (
        clk             : in  std_logic;
        rst             : in  std_logic;

        -- Estado do Jogo
        modo_jogo       : in  integer range 1 to 3;
        linha_atual     : in  integer range 0 to 9;
        cursor_atual    : in  integer range 0 to 5;
        palavra_dig     : in  tipo_palavra;
        hist_palavras   : in  tipo_historico_palavras;
        hist_analises   : in  tipo_vetor_historico_analises;
        vitorias_in     : in  std_logic_vector(3 downto 0);

        -- Estatisticas e controle da janela popup
        mostrar_stats   : in  std_logic;
        stats_termo     : in  array_termo_t;
        stats_dueto     : in  array_dueto_t;
        stats_quarteto  : in  array_quarteto_t;
        max_termo_in    : in  tipo_contador_stats;
        max_dueto_in    : in  tipo_contador_stats;
        max_quarteto_in : in  tipo_contador_stats;

        matriz_tela_out : out tipo_grade_jogo
    );
end Montador_Matriz;

architecture Comportamento of Montador_Matriz is
    type tipo_estado_montador is (INICIO_VARREDURA, PROCESSA_CELULA, FIM_VARREDURA);
    signal estado_atual : tipo_estado_montador := INICIO_VARREDURA;

    signal varredura_linha  : integer range 0 to 10 := 0;
    signal varredura_coluna : integer range 0 to 31 := 0;

    signal memoria_tela : tipo_grade_jogo := (others => (others => PALETA_TITULO & SPRITE_VAZIO));

    -- Converte inteiro 0..99 em dezena e unidade sem divisao em hardware
    procedure split_dec(
        val : in  integer range 0 to 99;
        dez : out integer range 0 to 9;
        uni : out integer range 0 to 9
    ) is
    begin
        if    val >= 90 then dez := 9; uni := val - 90;
        elsif val >= 80 then dez := 8; uni := val - 80;
        elsif val >= 70 then dez := 7; uni := val - 70;
        elsif val >= 60 then dez := 6; uni := val - 60;
        elsif val >= 50 then dez := 5; uni := val - 50;
        elsif val >= 40 then dez := 4; uni := val - 40;
        elsif val >= 30 then dez := 3; uni := val - 30;
        elsif val >= 20 then dez := 2; uni := val - 20;
        elsif val >= 10 then dez := 1; uni := val - 10;
        else                 dez := 0; uni := val;
        end if;
    end procedure;

    -- Calcula tamanho proporcional arredondado da barra (0..10 tiles) sem divisao:
    -- round(val * 10 / max_v) >= k  <=>  20 * val >= (2*k - 1) * max_v
    function calc_barra(val : integer; max_v : integer) return integer is
        variable v20 : integer;
    begin
        if val <= 0 or max_v <= 0 then
            return 0;
        end if;
        v20 := val * 20;
        if    v20 >= max_v * 19 then return 10;
        elsif v20 >= max_v * 17 then return 9;
        elsif v20 >= max_v * 15 then return 8;
        elsif v20 >= max_v * 13 then return 7;
        elsif v20 >= max_v * 11 then return 6;
        elsif v20 >= max_v * 9  then return 5;
        elsif v20 >= max_v * 7  then return 4;
        elsif v20 >= max_v * 5  then return 3;
        elsif v20 >= max_v * 3  then return 2;
        else                         return 1; -- Qualquer contagem > 0 mostra pelo menos 1 bloco
        end if;
    end function;

    function sprite_dig(d : integer range 0 to 9) return tipo_sprite_id is
    begin
        return "10" & std_logic_vector(to_unsigned(d, 4));
    end function;

begin
    matriz_tela_out <= memoria_tela;

    process(clk)
        variable pertence_ao_tabuleiro : boolean;
        variable indice_tabuleiro      : integer range 0 to 3;
        variable indice_letra          : integer range 0 to 4;
        variable indice_tentativa      : integer range 0 to 8;
        variable cor_da_analise        : tipo_estado_letra;
        variable celula_calculada      : tipo_celula_tela;

        -- Variaveis da janela popup de estatisticas
        variable lin_ini, lin_fim      : integer range 0 to 10;
        variable na_janela_stats       : boolean;
        variable bar_idx               : integer range 0 to 10;
        variable val_stat              : integer range 0 to 99;
        variable max_stat              : integer range 0 to 99;
        variable tot_stat              : integer range 0 to 99;
        variable tam_barra             : integer range 0 to 10;
        variable eh_linha_derrota      : boolean;
        variable dez, uni              : integer range 0 to 9;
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
                        celula_calculada      := PALETA_TITULO & SPRITE_VAZIO;
                        pertence_ao_tabuleiro := false;
                        indice_tabuleiro      := 0;
                        indice_letra          := 0;

                        -- =====================================================
                        -- 1. RENDERIZACAO DOS TABULEIROS (linhas 1..9 da grade)
                        -- =====================================================
                        if varredura_linha >= 1 and varredura_linha <= 9 then
                            indice_tentativa := varredura_linha - 1;

                            if (modo_jogo = 1 and indice_tentativa <= 5) or
                               (modo_jogo = 2 and indice_tentativa <= 6) or
                               (modo_jogo = 3 and indice_tentativa <= 8) then

                                if modo_jogo = 1 then
                                    if varredura_coluna >= 13 and varredura_coluna <= 17 then
                                        pertence_ao_tabuleiro := true;
                                        indice_tabuleiro      := 0;
                                        indice_letra          := varredura_coluna - 13;
                                    end if;

                                elsif modo_jogo = 2 then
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
                                            celula_calculada := PALETA_BLOQUEADO & SPRITE_VAZIO;
                                        else
                                            celula_calculada := '0' & cor_da_analise & '0' & hist_palavras(indice_tentativa)(indice_letra);
                                        end if;

                                    elsif indice_tentativa = linha_atual then
                                        if vitorias_in(indice_tabuleiro) = '1' then
                                            celula_calculada := PALETA_BLOQUEADO & SPRITE_VAZIO;
                                        else
                                            if cursor_atual = indice_letra then
                                                celula_calculada := PALETA_CURSOR & '0' & palavra_dig(indice_letra);
                                            else
                                                celula_calculada := PALETA_DIGITANDO & '0' & palavra_dig(indice_letra);
                                            end if;
                                        end if;

                                    else
                                        celula_calculada := PALETA_BLOQUEADO & SPRITE_VAZIO;
                                    end if;
                                end if;
                            end if;
                        end if;

                        -- =====================================================
                        -- 2. OVERLAY CENTRAL DA JANELA DE ESTATISTICAS
                        --    Colunas 8..23 (16 blocos), centralizada na tela
                        -- =====================================================
                        if mostrar_stats = '1' then
                            if modo_jogo = 1 then
                                lin_ini  := 1; lin_fim := 8;  -- Cabecalho + 6 vitorias + X
                                tot_stat := to_integer(stats_termo(7));
                                max_stat := to_integer(max_termo_in);
                            elsif modo_jogo = 2 then
                                lin_ini  := 1; lin_fim := 9;  -- Cabecalho + 7 vitorias + X
                                tot_stat := to_integer(stats_dueto(8));
                                max_stat := to_integer(max_dueto_in);
                            else
                                lin_ini  := 0; lin_fim := 10; -- Cabecalho + 9 vitorias + X
                                tot_stat := to_integer(stats_quarteto(10));
                                max_stat := to_integer(max_quarteto_in);
                            end if;

                            na_janela_stats := (varredura_coluna >= 8 and varredura_coluna <= 23 and
                                                varredura_linha >= lin_ini and varredura_linha <= lin_fim);

                            if na_janela_stats then
                                -- Fundo padrao da janela de estatisticas (PALETA_TITULO)
                                celula_calculada := PALETA_TITULO & SPRITE_VAZIO;

                                -- LINHA DE CABECALHO: Nome do Modo + Total (T:XX)
                                if varredura_linha = lin_ini then
                                    split_dec(tot_stat, dez, uni);
                                    if modo_jogo = 1 then
                                        case varredura_coluna is
                                            when 9  => celula_calculada := PALETA_TITULO & '0' & LETRA_T;
                                            when 10 => celula_calculada := PALETA_TITULO & '0' & LETRA_E;
                                            when 11 => celula_calculada := PALETA_TITULO & '0' & LETRA_R;
                                            when 12 => celula_calculada := PALETA_TITULO & '0' & LETRA_M;
                                            when 13 => celula_calculada := PALETA_TITULO & '0' & LETRA_O;
                                            when others => null;
                                        end case;
                                    elsif modo_jogo = 2 then
                                        case varredura_coluna is
                                            when 9  => celula_calculada := PALETA_TITULO & '0' & LETRA_D;
                                            when 10 => celula_calculada := PALETA_TITULO & '0' & LETRA_U;
                                            when 11 => celula_calculada := PALETA_TITULO & '0' & LETRA_E;
                                            when 12 => celula_calculada := PALETA_TITULO & '0' & LETRA_T;
                                            when 13 => celula_calculada := PALETA_TITULO & '0' & LETRA_O;
                                            when others => null;
                                        end case;
                                    else
                                        case varredura_coluna is
                                            when 9  => celula_calculada := PALETA_TITULO & '0' & LETRA_Q;
                                            when 10 => celula_calculada := PALETA_TITULO & '0' & LETRA_U;
                                            when 11 => celula_calculada := PALETA_TITULO & '0' & LETRA_A;
                                            when 12 => celula_calculada := PALETA_TITULO & '0' & LETRA_R;
                                            when 13 => celula_calculada := PALETA_TITULO & '0' & LETRA_T;
                                            when 14 => celula_calculada := PALETA_TITULO & '0' & LETRA_E;
                                            when 15 => celula_calculada := PALETA_TITULO & '0' & LETRA_T;
                                            when 16 => celula_calculada := PALETA_TITULO & '0' & LETRA_O;
                                            when others => null;
                                        end case;
                                    end if;

                                    if varredura_coluna = 19 then
                                        celula_calculada := PALETA_TITULO & '0' & LETRA_T;
                                    elsif varredura_coluna = 20 then
                                        celula_calculada := PALETA_TITULO & SPRITE_DOIS_PONTOS;
                                    elsif varredura_coluna = 21 then
                                        if dez > 0 then
                                            celula_calculada := PALETA_TITULO & sprite_dig(dez);
                                        end if;
                                    elsif varredura_coluna = 22 then
                                        celula_calculada := PALETA_TITULO & sprite_dig(uni);
                                    end if;

                                -- LINHAS DE BARRAS (1..6/7/9 e X para derrotas)
                                else
                                    bar_idx          := varredura_linha - lin_ini - 1;
                                    eh_linha_derrota := (varredura_linha = lin_fim);

                                    if modo_jogo = 1 then
                                        val_stat := to_integer(stats_termo(bar_idx));
                                    elsif modo_jogo = 2 then
                                        val_stat := to_integer(stats_dueto(bar_idx));
                                    else
                                        val_stat := to_integer(stats_quarteto(bar_idx));
                                    end if;

                                    tam_barra := calc_barra(val_stat, max_stat);
                                    split_dec(val_stat, dez, uni);

                                    if varredura_coluna = 9 then
                                        if eh_linha_derrota then
                                            celula_calculada := PALETA_TITULO & '0' & LETRA_X;
                                        else
                                            celula_calculada := PALETA_TITULO & sprite_dig(bar_idx + 1);
                                        end if;

                                    elsif varredura_coluna = 10 then
                                        celula_calculada := PALETA_TITULO & SPRITE_DOIS_PONTOS;

                                    elsif varredura_coluna >= 11 and varredura_coluna <= 20 then
                                        -- Barra proporcional continua (0..10 blocos; moda = 10 blocos)
                                        if (varredura_coluna - 11) < tam_barra then
                                            celula_calculada := PALETA_BARRA & SPRITE_VAZIO;
                                        end if;

                                    elsif varredura_coluna = 21 then
                                        if dez > 0 then
                                            celula_calculada := PALETA_TITULO & sprite_dig(dez);
                                        end if;

                                    elsif varredura_coluna = 22 then
                                        celula_calculada := PALETA_TITULO & sprite_dig(uni);
                                    end if;
                                end if;
                            end if;
                        end if;

                        memoria_tela(varredura_linha, varredura_coluna) <= celula_calculada;

                        if varredura_coluna = 31 then
                            varredura_coluna <= 0;
                            if varredura_linha = 10 then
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
