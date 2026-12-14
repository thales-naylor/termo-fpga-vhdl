library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

use work.termo_pkg.all;
use work.banco_sprites_pkg.all;

entity rom_sprites is
    port (
        clka  : in  std_logic;
        addra : in  std_logic_vector(9 downto 0); -- [9:4] = sprite (0..63) | [3:0] = linha Y (0..15)
        douta : out tipo_linha_sprite
    );
end rom_sprites;

architecture sim of rom_sprites is
begin

    -- Leitura sincrona de array 1D (inferido diretamente em 1 BRAM RAMB16BWE pelo XST)
    process(clka)
    begin
        if rising_edge(clka) then
            douta <= SPRITES_ROM_1D(to_integer(unsigned(addra)));
        end if;
    end process;

end sim;
