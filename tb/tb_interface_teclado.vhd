-- Testbench do modulo Interface_Teclado (PS/2 Set 2)
-- Testa debounce, typematic repeat, rollover, prefixo 0xE0, tecla nao mapeada e repeticao.

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.termo_pkg.all;

entity tb_Interface_Teclado is
end tb_Interface_Teclado;

architecture sim of tb_Interface_Teclado is

    component Interface_Teclado
        Generic (
            CICLOS_DEB  : integer := 200;  -- 4 us a 50 MHz
            CICLO_PAUSA : integer := 3000  -- 60 us a 50 MHz
        );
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

    signal clk_tb           : std_logic := '0';
    signal reset_tb         : std_logic := '0';
    signal ps2_clk_tb       : std_logic := '1';
    signal ps2_dados_tb     : std_logic := '1';

    signal letra_out_tb     : tipo_letra;
    signal controles_out_tb : tipo_controles_teclado;
    signal tecla_valida_tb  : std_logic;

    -- Sinais auxiliares para visualizacao na waveform
    signal fase_teste            : integer := 0;
    signal ultimo_codigo_enviado : std_logic_vector(7 downto 0) := (others => '0');
    signal letra_char_tb         : character := ' ';
    signal saida_legivel_tb      : string(1 to 10) := "          ";

    constant CLK_PERIOD      : time := 20 ns; -- 50 MHz
    constant PS2_HALF_PERIOD : time := 25 us; -- 20 kHz

begin

    DUT: Interface_Teclado
        generic map (
            CICLOS_DEB  => 200,
            CICLO_PAUSA => 3000
        )
        port map (
            clk           => clk_tb,
            reset         => reset_tb,
            ps2_clk       => ps2_clk_tb,
            ps2_dados     => ps2_dados_tb,
            letra_out     => letra_out_tb,
            controles_out => controles_out_tb,
            tecla_valida  => tecla_valida_tb
        );

    clk_process: process
    begin
        clk_tb <= '0'; wait for CLK_PERIOD / 2;
        clk_tb <= '1'; wait for CLK_PERIOD / 2;
    end process;

    -- Conversao de letra/controle para texto na waveform
    process(letra_out_tb, controles_out_tb, tecla_valida_tb)
        variable idx : integer;
        variable ch  : character;
    begin
        idx := to_integer(unsigned(letra_out_tb));

        if idx >= 1 and idx <= 26 then
            ch := character'val(character'pos('A') + idx - 1);
        else
            ch := ' ';
        end if;
        letra_char_tb <= ch;

        if tecla_valida_tb = '1' then
            if idx >= 1 and idx <= 26 then
                saida_legivel_tb <= "LETRA " & ch & "   ";
            elsif controles_out_tb.enter = '1' then
                saida_legivel_tb <= "ENTER     ";
            elsif controles_out_tb.backsp = '1' then
                saida_legivel_tb <= "BACKSPACE ";
            elsif controles_out_tb.esc = '1' then
                saida_legivel_tb <= "ESC       ";
            elsif controles_out_tb.esquerda = '1' then
                saida_legivel_tb <= "ESQUERDA  ";
            elsif controles_out_tb.direita = '1' then
                saida_legivel_tb <= "DIREITA   ";
            elsif controles_out_tb.modo_1 = '1' then
                saida_legivel_tb <= "MODO 1    ";
            elsif controles_out_tb.modo_2 = '1' then
                saida_legivel_tb <= "MODO 2    ";
            elsif controles_out_tb.modo_3 = '1' then
                saida_legivel_tb <= "MODO 3    ";
            elsif controles_out_tb.stats = '1' then
                saida_legivel_tb <= "STATS     ";
            else
                saida_legivel_tb <= "DESCONHEC ";
            end if;
        end if;
    end process;

    -- Estimulos PS/2
    process
        -- Envia um frame PS/2 de 11 bits (start, 8 bits LSB primeiro, paridade impar, stop)
        procedure enviar_byte_ps2(dado : in std_logic_vector(7 downto 0)) is
            variable paridade : std_logic := '1';
        begin
            ultimo_codigo_enviado <= dado;

            for i in 0 to 7 loop
                paridade := paridade xor dado(i);
            end loop;

            -- Start bit
            ps2_dados_tb <= '0';
            wait for PS2_HALF_PERIOD;
            ps2_clk_tb <= '0'; wait for PS2_HALF_PERIOD;
            ps2_clk_tb <= '1';

            -- 8 bits de dados
            for i in 0 to 7 loop
                ps2_dados_tb <= dado(i);
                wait for PS2_HALF_PERIOD;
                ps2_clk_tb <= '0'; wait for PS2_HALF_PERIOD;
                ps2_clk_tb <= '1';
            end loop;

            -- Paridade
            ps2_dados_tb <= paridade;
            wait for PS2_HALF_PERIOD;
            ps2_clk_tb <= '0'; wait for PS2_HALF_PERIOD;
            ps2_clk_tb <= '1';

            -- Stop bit
            ps2_dados_tb <= '1';
            wait for PS2_HALF_PERIOD;
            ps2_clk_tb <= '0'; wait for PS2_HALF_PERIOD;
            ps2_clk_tb <= '1';

            wait for 100 us;
        end procedure;

        -- Pulsos curtos (< 4 us) para testar o debounce
        procedure injetar_ruido is
        begin
            for k in 1 to 6 loop
                ps2_clk_tb   <= '0';
                ps2_dados_tb <= '0';
                wait for 800 ns;
                ps2_clk_tb   <= '1';
                ps2_dados_tb <= '1';
                wait for 1200 ns;
            end loop;
            wait for 50 us;
        end procedure;

    begin
        reset_tb     <= '1';
        ps2_clk_tb   <= '1';
        ps2_dados_tb <= '1';
        wait for 2 us;
        reset_tb <= '0';
        wait for 50 us;

        -- Fase 1: ruido em repouso
        fase_teste <= 1;
        injetar_ruido;

        -- Fase 2: tecla 'A' (0x1C) segurada (multiplos make codes)
        fase_teste <= 2;
        enviar_byte_ps2(x"1C");
        enviar_byte_ps2(x"1C");
        enviar_byte_ps2(x"1C");
        enviar_byte_ps2(x"F0");
        enviar_byte_ps2(x"1C");
        wait for 200 us;

        -- Fase 3: rollover (M e O pressionadas juntas)
        fase_teste <= 3;
        enviar_byte_ps2(x"3A"); -- M
        enviar_byte_ps2(x"44"); -- O
        enviar_byte_ps2(x"F0");
        enviar_byte_ps2(x"44"); -- solta O
        enviar_byte_ps2(x"F0");
        enviar_byte_ps2(x"3A"); -- solta M
        wait for 200 us;

        -- Fase 4: setas esquerda e direita (prefixo 0xE0)
        fase_teste <= 4;
        enviar_byte_ps2(x"E0");
        enviar_byte_ps2(x"6B");
        enviar_byte_ps2(x"E0");
        enviar_byte_ps2(x"F0");
        enviar_byte_ps2(x"6B");

        enviar_byte_ps2(x"E0");
        enviar_byte_ps2(x"74");
        enviar_byte_ps2(x"E0");
        enviar_byte_ps2(x"F0");
        enviar_byte_ps2(x"74");
        wait for 200 us;

        -- Fase 5: tecla nao mapeada (Shift 0x12) com ruido no meio
        fase_teste <= 5;
        enviar_byte_ps2(x"12");
        injetar_ruido;
        enviar_byte_ps2(x"F0");
        enviar_byte_ps2(x"12");
        wait for 200 us;

        -- Fase 6: Enter (0x5A)
        fase_teste <= 6;
        enviar_byte_ps2(x"5A");
        enviar_byte_ps2(x"F0");
        enviar_byte_ps2(x"5A");
        wait for 200 us;

        -- Fase 7: letra 'S' (0x1B) digitada duas vezes seguidas
        fase_teste <= 7;
        enviar_byte_ps2(x"1B");
        enviar_byte_ps2(x"F0");
        enviar_byte_ps2(x"1B");
        wait for 200 us;

        enviar_byte_ps2(x"1B");
        enviar_byte_ps2(x"F0");
        enviar_byte_ps2(x"1B");
        wait for 200 us;

        assert false report "Fim da simulacao do teclado." severity failure;
    end process;

end sim;
