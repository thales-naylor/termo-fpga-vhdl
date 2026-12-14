library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Pacote de estatisticas: cada array inclui o elemento extra no final com o total de partidas do modo
package estatisticas_pkg is
    subtype tipo_contador_stats is unsigned(6 downto 0); -- 0 a 99 (2 digitos decimais)

    type array_termo_t    is array (0 to 7)  of tipo_contador_stats; -- 0..5: vitorias | 6: derrotas | 7: total
    type array_dueto_t    is array (0 to 8)  of tipo_contador_stats; -- 0..6: vitorias | 7: derrotas | 8: total
    type array_quarteto_t is array (0 to 10) of tipo_contador_stats; -- 0..8: vitorias | 9: derrotas | 10: total
end package estatisticas_pkg;

--------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.estatisticas_pkg.all;

entity estatisticas is
    Port (
        clk             : in  STD_LOGIC;
        rst             : in  STD_LOGIC; -- Ligar apenas no rst_btn fisico (nao no reset de partida)
        flag_vitoria    : in  STD_LOGIC;
        flag_derrota    : in  STD_LOGIC;
        modo_jogo       : in  integer range 1 to 3; -- 1: Termo, 2: Dueto, 3: Quarteto
        tentativa_atual : in  integer range 0 to 9; -- Valor de linha_atual_out (ja incrementado em AVALIA_TURNO)

        out_termo       : out array_termo_t;
        out_dueto       : out array_dueto_t;
        out_quarteto    : out array_quarteto_t;

        -- Moda (maior contagem entre as barras de cada modo, para escalar as barras sem divisao)
        max_termo_out    : out tipo_contador_stats;
        max_dueto_out    : out tipo_contador_stats;
        max_quarteto_out : out tipo_contador_stats
    );
end estatisticas;

architecture Behavioral of estatisticas is

    signal hist_termo    : array_termo_t    := (others => (others => '0'));
    signal hist_dueto    : array_dueto_t    := (others => (others => '0'));
    signal hist_quarteto : array_quarteto_t := (others => (others => '0'));

    signal reg_max_termo    : tipo_contador_stats := (others => '0');
    signal reg_max_dueto    : tipo_contador_stats := (others => '0');
    signal reg_max_quarteto : tipo_contador_stats := (others => '0');

    signal fim_jogo     : STD_LOGIC;
    signal fim_jogo_ant : STD_LOGIC := '0';

begin

    fim_jogo <= flag_vitoria or flag_derrota;

    process(clk, rst)
        variable indice   : integer range 0 to 15;
        variable novo_val : tipo_contador_stats;
    begin
        if rst = '1' then
            hist_termo       <= (others => (others => '0'));
            hist_dueto       <= (others => (others => '0'));
            hist_quarteto    <= (others => (others => '0'));
            reg_max_termo    <= (others => '0');
            reg_max_dueto    <= (others => '0');
            reg_max_quarteto <= (others => '0');
            fim_jogo_ant     <= '0';

        elsif rising_edge(clk) then
            fim_jogo_ant <= fim_jogo;

            -- Executa exatamente 1 vez na borda de subida do fim da partida
            if fim_jogo = '1' and fim_jogo_ant = '0' then

                if flag_vitoria = '1' then
                    if tentativa_atual > 0 then
                        indice := tentativa_atual - 1;
                    else
                        indice := 0;
                    end if;
                else
                    indice := 15;
                end if;

                case modo_jogo is
                    when 1 => -- TERMO (0..5 vitorias, 6 derrotas, 7 total)
                        if hist_termo(7) < 99 then
                            hist_termo(7) <= hist_termo(7) + 1;
                        end if;

                        if flag_derrota = '1' then
                            if hist_termo(6) < 99 then
                                novo_val := hist_termo(6) + 1;
                                hist_termo(6) <= novo_val;
                                if novo_val > reg_max_termo then
                                    reg_max_termo <= novo_val;
                                end if;
                            end if;
                        elsif indice <= 5 then
                            if hist_termo(indice) < 99 then
                                novo_val := hist_termo(indice) + 1;
                                hist_termo(indice) <= novo_val;
                                if novo_val > reg_max_termo then
                                    reg_max_termo <= novo_val;
                                end if;
                            end if;
                        end if;

                    when 2 => -- DUETO (0..6 vitorias, 7 derrotas, 8 total)
                        if hist_dueto(8) < 99 then
                            hist_dueto(8) <= hist_dueto(8) + 1;
                        end if;

                        if flag_derrota = '1' then
                            if hist_dueto(7) < 99 then
                                novo_val := hist_dueto(7) + 1;
                                hist_dueto(7) <= novo_val;
                                if novo_val > reg_max_dueto then
                                    reg_max_dueto <= novo_val;
                                end if;
                            end if;
                        elsif indice <= 6 then
                            if hist_dueto(indice) < 99 then
                                novo_val := hist_dueto(indice) + 1;
                                hist_dueto(indice) <= novo_val;
                                if novo_val > reg_max_dueto then
                                    reg_max_dueto <= novo_val;
                                end if;
                            end if;
                        end if;

                    when 3 => -- QUARTETO (0..8 vitorias, 9 derrotas, 10 total)
                        if hist_quarteto(10) < 99 then
                            hist_quarteto(10) <= hist_quarteto(10) + 1;
                        end if;

                        if flag_derrota = '1' then
                            if hist_quarteto(9) < 99 then
                                novo_val := hist_quarteto(9) + 1;
                                hist_quarteto(9) <= novo_val;
                                if novo_val > reg_max_quarteto then
                                    reg_max_quarteto <= novo_val;
                                end if;
                            end if;
                        elsif indice <= 8 then
                            if hist_quarteto(indice) < 99 then
                                novo_val := hist_quarteto(indice) + 1;
                                hist_quarteto(indice) <= novo_val;
                                if novo_val > reg_max_quarteto then
                                    reg_max_quarteto <= novo_val;
                                end if;
                            end if;
                        end if;

                    when others =>
                        null;
                end case;
            end if;
        end if;
    end process;

    out_termo        <= hist_termo;
    out_dueto        <= hist_dueto;
    out_quarteto     <= hist_quarteto;
    max_termo_out    <= reg_max_termo;
    max_dueto_out    <= reg_max_dueto;
    max_quarteto_out <= reg_max_quarteto;

end Behavioral;
