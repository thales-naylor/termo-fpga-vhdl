----------------------------------------------------------------------------------
-- MODULO: ROM de Palavras (Simulacao em VHDL puro - 32 palavras)
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.termo_pkg.all;

entity rom_xilinx_palavras is
    Port (
        clka  : in  std_logic;
        addra : in  std_logic_vector(BITS_ENDERECO - 1 downto 0);
        douta : out std_logic_vector(24 downto 0)
    );
end rom_xilinx_palavras;

architecture Comportamento of rom_xilinx_palavras is

    type tipo_rom_palavras is array (0 to 31) of std_logic_vector(24 downto 0);

    constant MEM_PALAVRAS : tipo_rom_palavras := (
        0  => LETRA_T & LETRA_E & LETRA_R & LETRA_M & LETRA_O, -- TERMO
        1  => LETRA_P & LETRA_L & LETRA_A & LETRA_C & LETRA_A, -- PLACA
        2  => LETRA_S & LETRA_A & LETRA_L & LETRA_T & LETRA_O, -- SALTO
        3  => LETRA_C & LETRA_A & LETRA_M & LETRA_P & LETRA_O, -- CAMPO
        4  => LETRA_N & LETRA_U & LETRA_V & LETRA_E & LETRA_M, -- NUVEM
        5  => LETRA_P & LETRA_O & LETRA_R & LETRA_T & LETRA_A, -- PORTA
        6  => LETRA_D & LETRA_I & LETRA_S & LETRA_C & LETRA_O, -- DISCO
        7  => LETRA_L & LETRA_I & LETRA_M & LETRA_P & LETRA_O, -- LIMPO
        8  => LETRA_B & LETRA_R & LETRA_U & LETRA_X & LETRA_A, -- BRUXA
        9  => LETRA_T & LETRA_R & LETRA_I & LETRA_G & LETRA_O, -- TRIGO
        10 => LETRA_P & LETRA_R & LETRA_A & LETRA_T & LETRA_O, -- PRATO
        11 => LETRA_F & LETRA_O & LETRA_C & LETRA_O & LETRA_S, -- FOCOS
        12 => LETRA_G & LETRA_R & LETRA_I & LETRA_P & LETRA_E, -- GRIPE
        13 => LETRA_J & LETRA_O & LETRA_G & LETRA_O & LETRA_S, -- JOGOS
        14 => LETRA_C & LETRA_O & LETRA_I & LETRA_S & LETRA_A, -- COISA
        15 => LETRA_C & LETRA_L & LETRA_I & LETRA_M & LETRA_A, -- CLIMA
        16 => LETRA_L & LETRA_I & LETRA_V & LETRA_R & LETRA_O, -- LIVRO
        17 => LETRA_P & LETRA_E & LETRA_D & LETRA_R & LETRA_A, -- PEDRA
        18 => LETRA_F & LETRA_E & LETRA_S & LETRA_T & LETRA_A, -- FESTA
        19 => LETRA_M & LETRA_U & LETRA_N & LETRA_D & LETRA_O, -- MUNDO
        20 => LETRA_T & LETRA_E & LETRA_M & LETRA_P & LETRA_O, -- TEMPO
        21 => LETRA_N & LETRA_O & LETRA_I & LETRA_T & LETRA_E, -- NOITE
        22 => LETRA_V & LETRA_E & LETRA_R & LETRA_D & LETRA_E, -- VERDE
        23 => LETRA_C & LETRA_H & LETRA_A & LETRA_V & LETRA_E, -- CHAVE
        24 => LETRA_S & LETRA_O & LETRA_N & LETRA_H & LETRA_O, -- SONHO
        25 => LETRA_B & LETRA_A & LETRA_N & LETRA_C & LETRA_O, -- BANCO
        26 => LETRA_V & LETRA_E & LETRA_N & LETRA_T & LETRA_O, -- VENTO
        27 => LETRA_P & LETRA_R & LETRA_A & LETRA_I & LETRA_A, -- PRAIA
        28 => LETRA_C & LETRA_A & LETRA_R & LETRA_T & LETRA_A, -- CARTA
        29 => LETRA_S & LETRA_O & LETRA_R & LETRA_T & LETRA_E, -- SORTE
        30 => LETRA_F & LETRA_O & LETRA_R & LETRA_T & LETRA_E, -- FORTE
        31 => LETRA_T & LETRA_I & LETRA_G & LETRA_R & LETRA_E  -- TIGRE
    );

begin

    process(clka)
    begin
        if rising_edge(clka) then
            douta <= MEM_PALAVRAS(to_integer(unsigned(addra(4 downto 0))));
        end if;
    end process;

end Comportamento;