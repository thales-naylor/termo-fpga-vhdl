----------------------------------------------------------------------------------
-- MODULO: Interface de Digitacao (FSM do Cursor)
-- Descricao: Maquina de estados responsavel por gerenciar a insercao de dados,
-- navegacao posicional e validacao de preenchimento do buffer de digitacao.
-- O controle de estado e mapeado diretamente na posicao do cursor (0 a 5).
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.termo_pkg.all;

entity Interface_Digitacao is
    Port (
        clk             : in  std_logic;
        rst             : in  std_logic;

        -- Barramentos de Entrada (Interface PS/2)
        letra_in        : in  tipo_letra;
        controles_in    : in  tipo_controles_teclado;
        tecla_valida    : in  std_logic;

        -- Barramentos de Saida (Motor Principal e Renderizacao)
        palavra_out     : out tipo_palavra;
        cursor_out      : out integer range 0 to 5;
        confirmar_chute : out std_logic
    );
end Interface_Digitacao;

architecture Comportamento of Interface_Digitacao is

    -- Registrador principal do buffer de digitacao
    signal reg_palavra   : tipo_palavra := (others => LETRA_VAZIA);

    -- Limites: 0 a 4 (lacunas ativas) | 5 (estado de transbordo/buffer cheio)
    signal estado_cursor : integer range 0 to 5 := 0;

    -- Controle de limpeza segura apos o Enter (mantem dado estavel para o Analista)
    signal aguardando_limpeza : std_logic := '0';
    signal cont_limpeza       : integer range 0 to 63 := 0;

begin

    palavra_out <= reg_palavra;
    cursor_out  <= estado_cursor;

    process(clk, rst)
    begin
        if rst = '1' then
            reg_palavra        <= (others => LETRA_VAZIA);
            estado_cursor      <= 0;
            confirmar_chute    <= '0';
            aguardando_limpeza <= '0';
            cont_limpeza       <= 0;

        elsif rising_edge(clk) then

            confirmar_chute <= '0';

            -- Limpeza temporizada apos o envio do chute
            if aguardando_limpeza = '1' then
                if cont_limpeza = 63 then
                    reg_palavra        <= (others => LETRA_VAZIA);
                    estado_cursor      <= 0;
                    aguardando_limpeza <= '0';
                    cont_limpeza       <= 0;
                else
                    cont_limpeza <= cont_limpeza + 1;
                end if;

            elsif tecla_valida = '1' then

                -- ==========================================
                -- TRATAMENTO: Comando ESC
                -- ==========================================
                if controles_in.esc = '1' then
                    reg_palavra   <= (others => LETRA_VAZIA);
                    estado_cursor <= 0;

                -- ==========================================
                -- TRATAMENTO: Comando Seta Esquerda
                -- ==========================================
                elsif controles_in.esquerda = '1' then
                    if estado_cursor > 0 then
                        estado_cursor <= estado_cursor - 1;
                    end if;

                -- ==========================================
                -- TRATAMENTO: Comando Seta Direita
                -- ==========================================
                elsif controles_in.direita = '1' then
                    if estado_cursor < 4 then
                        estado_cursor <= estado_cursor + 1;
                    end if;

                -- ==========================================
                -- TRATAMENTO: Comando Backspace
                -- ==========================================
                elsif controles_in.backsp = '1' then
                    if estado_cursor = 5 then
                        estado_cursor  <= 4;
                        reg_palavra(4) <= LETRA_VAZIA;

                    elsif reg_palavra(estado_cursor) = LETRA_VAZIA then
                        if estado_cursor > 0 then
                            estado_cursor                  <= estado_cursor - 1;
                            reg_palavra(estado_cursor - 1) <= LETRA_VAZIA;
                        end if;

                    else
                        reg_palavra(estado_cursor) <= LETRA_VAZIA;
                    end if;

                -- ==========================================
                -- TRATAMENTO: Comando Enter
                -- ==========================================
                elsif controles_in.enter = '1' then
                    if (reg_palavra(0) /= LETRA_VAZIA) and
                       (reg_palavra(1) /= LETRA_VAZIA) and
                       (reg_palavra(2) /= LETRA_VAZIA) and
                       (reg_palavra(3) /= LETRA_VAZIA) and
                       (reg_palavra(4) /= LETRA_VAZIA) then

                        confirmar_chute    <= '1';
                        aguardando_limpeza <= '1';
                        cont_limpeza       <= 0;
                    end if;

                -- ==========================================
                -- TRATAMENTO: Insercao de Letra do Alfabeto
                -- ==========================================
                elsif letra_in /= LETRA_VAZIA then
                    if estado_cursor < 5 then
                        reg_palavra(estado_cursor) <= letra_in;

                        if estado_cursor = 0 then
                            if reg_palavra(1) = LETRA_VAZIA then estado_cursor <= 1;
                            elsif reg_palavra(2) = LETRA_VAZIA then estado_cursor <= 2;
                            elsif reg_palavra(3) = LETRA_VAZIA then estado_cursor <= 3;
                            elsif reg_palavra(4) = LETRA_VAZIA then estado_cursor <= 4;
                            else estado_cursor <= 5; end if;

                        elsif estado_cursor = 1 then
                            if reg_palavra(2) = LETRA_VAZIA then estado_cursor <= 2;
                            elsif reg_palavra(3) = LETRA_VAZIA then estado_cursor <= 3;
                            elsif reg_palavra(4) = LETRA_VAZIA then estado_cursor <= 4;
                            else estado_cursor <= 5; end if;

                        elsif estado_cursor = 2 then
                            if reg_palavra(3) = LETRA_VAZIA then estado_cursor <= 3;
                            elsif reg_palavra(4) = LETRA_VAZIA then estado_cursor <= 4;
                            else estado_cursor <= 5; end if;

                        elsif estado_cursor = 3 then
                            if reg_palavra(4) = LETRA_VAZIA then estado_cursor <= 4;
                            else estado_cursor <= 5; end if;

                        else
                            estado_cursor <= 5;
                        end if;
                    end if;
                end if;

            end if;
        end if;
    end process;

end Comportamento;