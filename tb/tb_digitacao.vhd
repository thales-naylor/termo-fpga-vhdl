-- Testbench do modulo Interface_Digitacao
-- Testa insercao, backspace, movimentacao do cursor, pulo para lacuna vazia, ESC e Enter.

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.termo_pkg.all;

entity tb_Interface_Digitacao is
end tb_Interface_Digitacao;

architecture sim of tb_Interface_Digitacao is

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

    signal clk_tb             : std_logic := '0';
    signal rst_tb             : std_logic := '0';
    signal letra_in_tb        : tipo_letra := LETRA_VAZIA;
    signal controles_in_tb    : tipo_controles_teclado := ('0', '0', '0', '0', '0', '0', '0', '0', '0');
    signal tecla_valida_tb    : std_logic := '0';
    signal palavra_out_tb     : tipo_palavra;
    signal cursor_out_tb      : integer range 0 to 5;
    signal confirmar_chute_tb : std_logic;

    -- Sinais auxiliares para leitura direta das letras na waveform
    signal letra_digitada_char : character := '_';
    signal palavra_formada_str : string(1 to 5) := "_____";

    constant CLK_PERIOD : time := 20 ns;

    function to_char(l : tipo_letra) return character is
    begin
        case l is
            when LETRA_A => return 'A'; when LETRA_B => return 'B';
            when LETRA_C => return 'C'; when LETRA_D => return 'D';
            when LETRA_E => return 'E'; when LETRA_F => return 'F';
            when LETRA_G => return 'G'; when LETRA_H => return 'H';
            when LETRA_I => return 'I'; when LETRA_J => return 'J';
            when LETRA_K => return 'K'; when LETRA_L => return 'L';
            when LETRA_M => return 'M'; when LETRA_N => return 'N';
            when LETRA_O => return 'O'; when LETRA_P => return 'P';
            when LETRA_Q => return 'Q'; when LETRA_R => return 'R';
            when LETRA_S => return 'S'; when LETRA_T => return 'T';
            when LETRA_U => return 'U'; when LETRA_V => return 'V';
            when LETRA_W => return 'W'; when LETRA_X => return 'X';
            when LETRA_Y => return 'Y'; when LETRA_Z => return 'Z';
            when others  => return '_';
        end case;
    end function;

begin

    DUT: Interface_Digitacao
        port map (
            clk             => clk_tb,
            rst             => rst_tb,
            letra_in        => letra_in_tb,
            controles_in    => controles_in_tb,
            tecla_valida    => tecla_valida_tb,
            palavra_out     => palavra_out_tb,
            cursor_out      => cursor_out_tb,
            confirmar_chute => confirmar_chute_tb
        );

    letra_digitada_char    <= to_char(letra_in_tb);
    palavra_formada_str(1) <= to_char(palavra_out_tb(0));
    palavra_formada_str(2) <= to_char(palavra_out_tb(1));
    palavra_formada_str(3) <= to_char(palavra_out_tb(2));
    palavra_formada_str(4) <= to_char(palavra_out_tb(3));
    palavra_formada_str(5) <= to_char(palavra_out_tb(4));

    clk_process : process
    begin
        clk_tb <= '0';
        wait for CLK_PERIOD / 2;
        clk_tb <= '1';
        wait for CLK_PERIOD / 2;
    end process;

    stim_proc: process
        constant CTRL_VAZIO : tipo_controles_teclado := ('0', '0', '0', '0', '0', '0', '0', '0', '0');

        procedure envia_tecla(l: tipo_letra; c: tipo_controles_teclado) is
        begin
            letra_in_tb     <= l;
            controles_in_tb <= c;
            tecla_valida_tb <= '1';
            wait for CLK_PERIOD;
            tecla_valida_tb <= '0';
            letra_in_tb     <= LETRA_VAZIA;
            controles_in_tb <= CTRL_VAZIO;
            wait for CLK_PERIOD * 4;
        end procedure;

        procedure aperta_backspace is
            variable ctrl : tipo_controles_teclado := CTRL_VAZIO;
        begin ctrl.backsp := '1'; envia_tecla(LETRA_VAZIA, ctrl); end procedure;

        procedure aperta_enter is
            variable ctrl : tipo_controles_teclado := CTRL_VAZIO;
        begin ctrl.enter := '1'; envia_tecla(LETRA_VAZIA, ctrl); end procedure;

        procedure move_esq is
            variable ctrl : tipo_controles_teclado := CTRL_VAZIO;
        begin ctrl.esquerda := '1'; envia_tecla(LETRA_VAZIA, ctrl); end procedure;

        procedure move_dir is
            variable ctrl : tipo_controles_teclado := CTRL_VAZIO;
        begin ctrl.direita := '1'; envia_tecla(LETRA_VAZIA, ctrl); end procedure;

        procedure aperta_esc is
            variable ctrl : tipo_controles_teclado := CTRL_VAZIO;
        begin ctrl.esc := '1'; envia_tecla(LETRA_VAZIA, ctrl); end procedure;

    begin
        -- Reset inicial
        rst_tb <= '1';
        wait for CLK_PERIOD * 2;
        rst_tb <= '0';
        wait for CLK_PERIOD * 2;

        -- Teste 1: Enter com palavra incompleta (nao deve confirmar)
        envia_tecla(LETRA_P, CTRL_VAZIO);
        envia_tecla(LETRA_O, CTRL_VAZIO);
        aperta_enter;

        -- Teste 2: Backspace, preenchimento completo ("PLACA") e excesso de letra
        aperta_backspace;
        envia_tecla(LETRA_L, CTRL_VAZIO);
        envia_tecla(LETRA_A, CTRL_VAZIO);
        envia_tecla(LETRA_C, CTRL_VAZIO);
        envia_tecla(LETRA_A, CTRL_VAZIO);

        envia_tecla(LETRA_S, CTRL_VAZIO); -- deve ser ignorada (cursor = 5)
        aperta_enter;
        aperta_esc;

        -- Teste 3: Preenchimento fora de ordem ("TERMO") e salto automatico do cursor
        envia_tecla(LETRA_T, CTRL_VAZIO);
        move_dir;
        move_dir;
        envia_tecla(LETRA_M, CTRL_VAZIO);
        envia_tecla(LETRA_O, CTRL_VAZIO);

        move_esq;
        move_esq;
        move_esq;
        move_esq;

        envia_tecla(LETRA_E, CTRL_VAZIO); -- cursor salta para lacuna 2
        envia_tecla(LETRA_R, CTRL_VAZIO); -- completa "TERMO"
        aperta_enter;

        -- Teste 4: Backspace no meio da palavra
        move_esq;
        move_esq;
        aperta_backspace;

        wait for CLK_PERIOD * 10;

        assert false report "Fim da simulacao." severity failure;
    end process;

end sim;
