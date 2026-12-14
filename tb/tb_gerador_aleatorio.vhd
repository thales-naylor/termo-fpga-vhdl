-- Testbench do modulo Gerador_Aleatorio (LFSR de 16 bits)
-- Verifica a distribuicao dos indices de endereco (BITS_ENDERECO bits) em leituras alternadas e seguidas.

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.termo_pkg.all;

entity tb_Gerador_Aleatorio is
end tb_Gerador_Aleatorio;

architecture sim of tb_Gerador_Aleatorio is

    component Gerador_Aleatorio
        Port (
            clk             : in  std_logic;
            gerar           : in  std_logic;
            numero_sorteado : out std_logic_vector(BITS_ENDERECO - 1 downto 0)
        );
    end component;

    signal clk_tb              : std_logic := '0';
    signal gerar_tb            : std_logic := '0';
    signal numero_sorteado_tb  : std_logic_vector(BITS_ENDERECO - 1 downto 0);
    signal numero_sorteado_int : integer := 0;

    constant CLK_PERIOD : time := 20 ns;

begin

    DUT: Gerador_Aleatorio
        port map (
            clk             => clk_tb,
            gerar           => gerar_tb,
            numero_sorteado => numero_sorteado_tb
        );

    numero_sorteado_int <= to_integer(unsigned(numero_sorteado_tb));

    clk_process : process
    begin
        clk_tb <= '0';
        wait for CLK_PERIOD / 2;
        clk_tb <= '1';
        wait for CLK_PERIOD / 2;
    end process;

    stim_proc: process
    begin
        gerar_tb <= '0';
        wait for CLK_PERIOD * 25;

        -- Teste 1: pulsos alternados (1 ciclo em alto, 1 em baixo)
        for i in 1 to 10 loop
            gerar_tb <= '1';
            wait for CLK_PERIOD;
            gerar_tb <= '0';
            wait for CLK_PERIOD;
        end loop;

        wait for CLK_PERIOD * 15;

        -- Teste 2: leitura continua por 15 ciclos
        gerar_tb <= '1';
        wait for CLK_PERIOD * 15;
        gerar_tb <= '0';

        wait for CLK_PERIOD * 20;

        assert false report "Fim da simulacao." severity failure;
    end process;

end sim;
