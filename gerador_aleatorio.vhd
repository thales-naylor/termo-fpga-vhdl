library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.termo_pkg.all;

entity Gerador_Aleatorio is
    Port (
        clk             : in  std_logic;
        gerar           : in  std_logic;
        numero_sorteado : out std_logic_vector(BITS_ENDERECO - 1 downto 0)
    );
end Gerador_Aleatorio;

architecture Comportamento of Gerador_Aleatorio is

    -- LFSR de 16 bits (periodo de 65.535 estados)
    -- Semente inicial arbitraria (nao pode ser toda zero)
    signal lfsr_reg : std_logic_vector(15 downto 0) := x"ACE1"; 
    
    signal feedback : std_logic;

begin

    -- Polinomio de Galois para 16 bits: x^16 + x^14 + x^13 + x^11 + 1
    feedback <= lfsr_reg(15) xor lfsr_reg(13) xor lfsr_reg(12) xor lfsr_reg(10);

    process(clk)
    begin
        if rising_edge(clk) then
            
            -- O LFSR desloca continuamente em background a 50 MHz
            lfsr_reg <= lfsr_reg(14 downto 0) & feedback;
            
            -- Quando solicitado, apenas fatia os bits inferiores que cabem no endereco
            if gerar = '1' then
                numero_sorteado <= lfsr_reg(BITS_ENDERECO - 1 downto 0);
            end if;
            
        end if;
    end process;

end Comportamento;