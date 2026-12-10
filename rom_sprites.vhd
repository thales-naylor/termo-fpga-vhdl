library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Pacotes do projeto
use work.termo_pkg.all;
use work.banco_sprites_pkg.all;

entity rom_sprites is
    port (
        clka  : in  std_logic;
        addra : in  std_logic_vector(8 downto 0);
        douta : out tipo_linha_sprite 
    );
end rom_sprites;

architecture sim of rom_sprites is
begin
    
    -- Processo síncrono para imitar o comportamento exato de uma BRAM na FPGA
    process(clka)
        variable id_letra_int : integer range 0 to 31;
        variable linha_int    : integer range 0 to 15;
    begin
        if rising_edge(clka) then
            
            -- Fatiamento do endereço composto de 9 bits
            -- Bits [8:4] (5 bits) = ID da Letra (0 a 31)
            id_letra_int := to_integer(unsigned(addra(8 downto 4)));
            
            -- Bits [3:0] (4 bits) = Linha do Sprite (0 a 15)
            linha_int    := to_integer(unsigned(addra(3 downto 0)));
            
            -- Acesso direto à constante SPRITES_ROM do banco_sprites_pkg
            douta <= SPRITES_ROM(id_letra_int)(linha_int);
            
        end if;
    end process;

end sim;