----------------------------------------------------------------------------------
-- MODULO: Banco de Palavras (Memoria ROM)
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.termo_pkg.all;

entity Banco_Palavras is
    Port (
        clk                  : in  std_logic;
        endereco_requisitado : in  std_logic_vector(BITS_ENDERECO - 1 downto 0);
        palavra_encontrada   : out tipo_palavra
    );
end Banco_Palavras;

architecture Comportamento of Banco_Palavras is

    component rom_xilinx_palavras
        Port (
            clka  : in  std_logic;
            addra : in  std_logic_vector(BITS_ENDERECO - 1 downto 0);
            douta : out std_logic_vector(24 downto 0)
        );
    end component;

    signal vetor_palavra : std_logic_vector(24 downto 0);

begin

    instancia_rom : rom_xilinx_palavras
        port map (
            clka  => clk,
            addra => endereco_requisitado,
            douta => vetor_palavra
        );

    palavra_encontrada(0) <= vetor_palavra(24 downto 20);
    palavra_encontrada(1) <= vetor_palavra(19 downto 15);
    palavra_encontrada(2) <= vetor_palavra(14 downto 10);
    palavra_encontrada(3) <= vetor_palavra(9 downto 5);
    palavra_encontrada(4) <= vetor_palavra(4 downto 0);

end Comportamento;