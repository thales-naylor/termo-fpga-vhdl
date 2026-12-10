----------------------------------------------------------------------------------
-- MODULO: Interface de Teclado PS/2 (Registro na Soltura - Break Code)
-- Descricao: Recebe pacotes seriais PS/2 (Set 2) em dominio unico de 50MHz,
-- aplica debounce, aguarda o prefixo 0xF0 e decodifica a tecla solta.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.termo_pkg.all;

entity Interface_Teclado is
    Generic (
        CICLOS_DEB  : integer := 200;  -- Filtro de debounce (50MHz -> 4us)
        CICLO_PAUSA : integer := 3000  -- Timeout de ociosidade (50MHz -> 60us)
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
end Interface_Teclado;

architecture Comportamento of Interface_Teclado is

    -- Sinais estabilizados (Debounce)
    signal deb_ps2_clk     : std_logic := '1';
    signal deb_ps2_clk_ant : std_logic := '1';
    signal deb_ps2_dados   : std_logic := '1';

    -- Recepcao serial (11 bits)
    signal shift_reg       : std_logic_vector(10 downto 0) := (others => '0');
    signal bit_idx         : integer range 0 to 10 := 0;
    signal count_pausa     : integer range 0 to CICLO_PAUSA := 0;

    -- Byte pronto
    signal scan_code       : std_logic_vector(7 downto 0) := (others => '0');
    signal byte_pronto     : std_logic := '0';

    -- FSM de decodificacao (somente soltura)
    type estado_teclado_t is (AGUARDA_F0, DECODIFICA_SOLTURA);
    signal estado_atual : estado_teclado_t := AGUARDA_F0;

begin

    -- =========================================================================
    -- 1. FILTRO DEBOUNCE (50 MHz)
    -- =========================================================================
    process(clk)
        variable count_clk, count_dados : integer range 0 to CICLOS_DEB := 0;
    begin
        if rising_edge(clk) then
            if deb_ps2_clk = ps2_clk then
                count_clk := 0;
            else
                count_clk := count_clk + 1;
                if count_clk = CICLOS_DEB then
                    deb_ps2_clk <= ps2_clk;
                    count_clk := 0;
                end if;
            end if;

            if deb_ps2_dados = ps2_dados then
                count_dados := 0;
            else
                count_dados := count_dados + 1;
                if count_dados = CICLOS_DEB then
                    deb_ps2_dados <= ps2_dados;
                    count_dados := 0;
                end if;
            end if;

            -- Registra estado anterior do clock PS/2 para detectar borda de descida
            deb_ps2_clk_ant <= deb_ps2_clk;
        end if;
    end process;

    -- =========================================================================
    -- 2. RECEPTOR SERIAL PS/2 + TIMEOUT (Tudo sincrono em 50 MHz)
    -- =========================================================================
    process(clk, reset)
    begin
        if reset = '1' then
            bit_idx     <= 0;
            count_pausa <= 0;
            byte_pronto <= '0';
            scan_code   <= (others => '0');
            shift_reg   <= (others => '0');

        elsif rising_edge(clk) then
            byte_pronto <= '0'; -- Pulso de 1 clock

            -- Borda de descida do PS/2 Clock
            if deb_ps2_clk_ant = '1' and deb_ps2_clk = '0' then
                count_pausa        <= 0;
                shift_reg(bit_idx) <= deb_ps2_dados;

                if bit_idx = 10 then
                    bit_idx     <= 0;
                    scan_code   <= shift_reg(8 downto 1);
                    byte_pronto <= '1';
                else
                    bit_idx <= bit_idx + 1;
                end if;

            -- Timeout: se o barramento ficar ocioso no meio de um pacote, reseta o indice
            elsif deb_ps2_clk = '1' then
                if count_pausa = CICLO_PAUSA then
                    bit_idx <= 0;
                else
                    count_pausa <= count_pausa + 1;
                end if;
            end if;
        end if;
    end process;

    -- =========================================================================
    -- 3. FSM DE DECODIFICACAO (REGISTRA APENAS NA SOLTURA: 0xF0 + SCAN_CODE)
    -- =========================================================================
    process(clk, reset)
        variable temp_controles : tipo_controles_teclado;
        variable temp_letra     : tipo_letra;
        variable eh_valida      : std_logic;
    begin
        if reset = '1' then
            estado_atual  <= AGUARDA_F0;
            tecla_valida  <= '0';
            letra_out     <= LETRA_VAZIA;
            controles_out <= ('0', '0', '0', '0', '0', '0', '0', '0');

        elsif rising_edge(clk) then
            tecla_valida <= '0'; -- Pulso de 1 clock

            case estado_atual is

                when AGUARDA_F0 =>
                    -- Ignora Make Codes, repeticoes e prefixos 0xE0 ate ver 0xF0
                    if byte_pronto = '1' and scan_code = x"F0" then
                        estado_atual <= DECODIFICA_SOLTURA;
                    end if;

                when DECODIFICA_SOLTURA =>
                    if byte_pronto = '1' then
                        temp_controles := ('0', '0', '0', '0', '0', '0', '0', '0');
                        temp_letra     := LETRA_VAZIA;
                        eh_valida      := '1';

                        -- Mapeamento Hexadecimal PS/2 (Scan Code Set 2)
                        case scan_code is
                            when x"1C" => temp_letra := LETRA_A;
                            when x"32" => temp_letra := LETRA_B;
                            when x"21" => temp_letra := LETRA_C;
                            when x"23" => temp_letra := LETRA_D;
                            when x"24" => temp_letra := LETRA_E;
                            when x"2B" => temp_letra := LETRA_F;
                            when x"34" => temp_letra := LETRA_G;
                            when x"33" => temp_letra := LETRA_H;
                            when x"43" => temp_letra := LETRA_I;
                            when x"3B" => temp_letra := LETRA_J;
                            when x"42" => temp_letra := LETRA_K;
                            when x"4B" => temp_letra := LETRA_L;
                            when x"3A" => temp_letra := LETRA_M;
                            when x"31" => temp_letra := LETRA_N;
                            when x"44" => temp_letra := LETRA_O;
                            when x"4D" => temp_letra := LETRA_P;
                            when x"15" => temp_letra := LETRA_Q;
                            when x"2D" => temp_letra := LETRA_R;
                            when x"1B" => temp_letra := LETRA_S;
                            when x"2C" => temp_letra := LETRA_T;
                            when x"3C" => temp_letra := LETRA_U;
                            when x"2A" => temp_letra := LETRA_V;
                            when x"1D" => temp_letra := LETRA_W;
                            when x"22" => temp_letra := LETRA_X;
                            when x"35" => temp_letra := LETRA_Y;
                            when x"1A" => temp_letra := LETRA_Z;

                            when x"5A" => temp_controles.enter    := '1';
                            when x"66" => temp_controles.backsp   := '1';
                            when x"76" => temp_controles.esc      := '1';
                            when x"16" => temp_controles.modo_1   := '1';
                            when x"1E" => temp_controles.modo_2   := '1';
                            when x"26" => temp_controles.modo_3   := '1';
                            when x"6B" => temp_controles.esquerda := '1';
                            when x"74" => temp_controles.direita  := '1';
                            when x"29" => temp_controles.direita  := '1';
                            when others => eh_valida := '0';
                        end case;

                        -- So envia pulso se a tecla pertencer ao jogo
                        if eh_valida = '1' then
                            letra_out     <= temp_letra;
                            controles_out <= temp_controles;
                            tecla_valida  <= '1';
                        end if;

                        estado_atual <= AGUARDA_F0;
                    end if;

            end case;
        end if;
    end process;

end Comportamento;