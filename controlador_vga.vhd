----------------------------------------------------------------------------------
-- MODULO: Controlador VGA e Renderizador
-- Descricao: Gera os pulsos de sincronismo para 640x480 @ 60Hz (Pixel Clock 25MHz).
-- Transforma as coordenadas vetoriais em indices espaciais via fatiamento de bits,
-- processa o offset central, acessa a BRAM e aplica o Dicionario de Paletas.
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.termo_pkg.all;

entity Controlador_VGA is
    Port (
        clk             : in  std_logic;
        rst             : in  std_logic;
        matriz_tela     : in  tipo_grade_jogo;

        -- Barramentos Fisicos VGA
        vga_hsync       : out std_logic;
        vga_vsync       : out std_logic;
        vga_r           : out std_logic_vector(3 downto 0);
        vga_g           : out std_logic_vector(3 downto 0);
        vga_b           : out std_logic_vector(3 downto 0)
    );
end Controlador_VGA;

architecture Comportamento of Controlador_VGA is

    -- =========================================================================
    -- 1. DECLARACAO DA MEMORIA BRAM (IP Core)
    -- =========================================================================
    component rom_sprites
        port (
            clka  : in  std_logic;
            addra : in  std_logic_vector(8 downto 0);
            douta : out tipo_linha_sprite
        );
    end component;

    signal endereco_rom : std_logic_vector(8 downto 0);
    signal linha_sprite : tipo_linha_sprite;

    -- =========================================================================
    -- 2. CONTADORES E SINCRONISMO (Usando unsigned para permitir fatiamento)
    -- =========================================================================
    signal clk_25MHz : std_logic := '0';

    signal h_count   : unsigned(9 downto 0) := (others => '0');
    signal v_count   : unsigned(9 downto 0) := (others => '0');

    signal video_on  : std_logic := '0';

    -- Sinais de Coordenadas e Mapeamento
    signal x_deslocado  : unsigned(9 downto 0);

    signal col_matriz   : integer range 0 to 39;
    signal lin_matriz   : integer range 0 to 29;

    signal x_interno    : integer range 0 to 15;
    signal y_interno    : integer range 0 to 15;

    -- Sinais de Renderizacao
    signal celula_atual : tipo_celula_tela;
    signal id_paleta    : std_logic_vector(2 downto 0);
    signal id_letra     : tipo_letra;
    signal bit_pixel    : std_logic;

begin

    -- Divisor de Clock Simples (50 MHz -> 25 MHz)
    process(clk)
    begin
        if rising_edge(clk) then
            clk_25MHz <= not clk_25MHz;
        end if;
    end process;

    -- =========================================================================
    -- GERADOR DE SINCRONISMO E VARREDURA
    -- =========================================================================
    process(clk_25MHz, rst)
    begin
        if rst = '1' then
            h_count <= (others => '0');
            v_count <= (others => '0');
        elsif rising_edge(clk_25MHz) then
            if h_count = 799 then
                h_count <= (others => '0');
                if v_count = 524 then
                    v_count <= (others => '0');
                else
                    v_count <= v_count + 1;
                end if;
            else
                h_count <= h_count + 1;
            end if;
        end if;
    end process;

    -- Definicao dos pulsos de Sync (Ativos em BAIXO)
    vga_hsync <= '0' when (h_count >= 656 and h_count <= 751) else '1';
    vga_vsync <= '0' when (v_count >= 490 and v_count <= 491) else '1';

    video_on  <= '1' when (h_count < 640 and v_count < 480) else '0';

    -- =========================================================================
    -- FATIAMENTO DE COORDENADAS E MULTIPLEXACAO LOGICA
    -- =========================================================================

    -- Aplica o offset geometrico (-8 pixels horizontal)
    x_deslocado <= h_count - 8 when (h_count >= 8 and h_count < 640) else (others => '0');

    -- Extracao vetorial de bits (Equivalente matematico a divisao por 16)
    col_matriz <= to_integer(x_deslocado(9 downto 4));
    lin_matriz <= to_integer(v_count(9 downto 4)) when (v_count < 480) else 0;

    -- Extracao vetorial de bits (Equivalente matematico ao modulo 16)
    x_interno  <= to_integer(x_deslocado(3 downto 0));
    y_interno  <= to_integer(v_count(3 downto 0));

    -- Busca a celula atual na matriz pre-processada
	 celula_atual <= matriz_tela(lin_matriz - 11, col_matriz - 4) when lin_matriz >= 11 and lin_matriz <= 19 and col_matriz >= 4 and col_matriz <=35 else "10100000";
	 id_paleta    <= celula_atual(7 downto 5);
    id_letra     <= celula_atual(4 downto 0);

    -- Composicao combinacional do endereco da ROM
    -- Concatenacao: 5 bits da letra e 4 bits internos do eixo Y (Total 9 bits)
    endereco_rom <= id_letra & std_logic_vector(v_count(3 downto 0));

    INST_BRAM: rom_sprites port map (
        clka  => clk,
        addra => endereco_rom,
        douta => linha_sprite
    );

    -- Mapeamento do bit horizontal (Sprite invertido left-to-right)
    bit_pixel <= linha_sprite(15 - x_interno);

    -- =========================================================================
    -- ESTAGIO DE COLORIZACAO (COM BORDAS DE 1 E 2 PIXELS)
    -- =========================================================================
    process(video_on, h_count, id_paleta, bit_pixel, x_interno, y_interno)
        variable v_rgb : tipo_cor_vga;
    begin
        if video_on = '1' then
            
            -- Tratamento das margens cegas globais da tela
            if h_count < 8 or h_count >= 632 then
                v_rgb := COR_BEGE;
                
            else
                -- 1. REGRA DO CURSOR: Borda de 2 pixels na cor de fundo (Bege)
                if id_paleta = PALETA_CURSOR and 
                   (x_interno <= 1 or x_interno >= 14 or y_interno <= 1 or y_interno >= 14) then
                    v_rgb := COR_BEGE;
                    
                -- 2. REGRA DOS DEMAIS TILES: Borda padrao de 1 pixel na cor de fundo (Bege)
                elsif x_interno = 0 or x_interno = 15 or y_interno = 0 or y_interno = 15 then
                    v_rgb := COR_BEGE;
                    
                -- 3. COLORIZACAO Letras
                elsif bit_pixel = '1' then
                    v_rgb := DICIONARIO_PALETAS(to_integer(unsigned(id_paleta))).cor_letra;
                    
                -- 4. COLORIZACAO Fundo
                else
                    v_rgb := DICIONARIO_PALETAS(to_integer(unsigned(id_paleta))).cor_fundo;
                end if;
            end if;
            
            vga_r <= v_rgb(11 downto 8);
            vga_g <= v_rgb(7 downto 4);
            vga_b <= v_rgb(3 downto 0);
            
        else
            -- Intervalo de Blanking obrigatorio
            vga_r <= "0000";
            vga_g <= "0000";
            vga_b <= "0000";
        end if;
    end process;

end Comportamento;