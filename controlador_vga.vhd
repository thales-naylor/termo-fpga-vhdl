----------------------------------------------------------------------------------
-- MODULO: Controlador VGA e Renderizador (Grade 11x32 + Barras Continuas)
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.termo_pkg.all;

entity Controlador_VGA is
    Port (
        clk         : in  std_logic;
        rst         : in  std_logic;
        matriz_tela : in  tipo_grade_jogo;

        vga_hsync   : out std_logic;
        vga_vsync   : out std_logic;
        vga_r       : out std_logic_vector(3 downto 0);
        vga_g       : out std_logic_vector(3 downto 0);
        vga_b       : out std_logic_vector(3 downto 0)
    );
end Controlador_VGA;

architecture Comportamento of Controlador_VGA is

    component rom_sprites
        port (
            clka  : in  std_logic;
            addra : in  std_logic_vector(9 downto 0);
            douta : out tipo_linha_sprite
        );
    end component;

    signal endereco_rom : std_logic_vector(9 downto 0);
    signal linha_sprite : tipo_linha_sprite;

    signal clk_25MHz    : std_logic := '0';
    signal h_count      : unsigned(9 downto 0) := (others => '0');
    signal v_count      : unsigned(9 downto 0) := (others => '0');
    signal video_on     : std_logic := '0';

    signal x_deslocado  : unsigned(9 downto 0);
    signal col_matriz   : integer range 0 to 39;
    signal lin_matriz   : integer range 0 to 29;
    signal x_interno    : integer range 0 to 15;
    signal y_interno    : integer range 0 to 15;

    signal celula_atual : tipo_celula_tela;
    signal id_paleta    : std_logic_vector(2 downto 0);
    signal id_sprite    : tipo_sprite_id;
    signal bit_pixel    : std_logic;

begin

    process(clk)
    begin
        if rising_edge(clk) then
            clk_25MHz <= not clk_25MHz;
        end if;
    end process;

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

    vga_hsync <= '0' when (h_count >= 656 and h_count <= 751) else '1';
    vga_vsync <= '0' when (v_count >= 490 and v_count <= 491) else '1';
    video_on  <= '1' when (h_count < 640 and v_count < 480) else '0';

    x_deslocado <= h_count - 8 when (h_count >= 8 and h_count < 640) else (others => '0');
    col_matriz  <= to_integer(x_deslocado(9 downto 4));
    lin_matriz  <= to_integer(v_count(9 downto 4)) when (v_count < 480) else 0;
    x_interno   <= to_integer(x_deslocado(3 downto 0));
    y_interno   <= to_integer(v_count(3 downto 0));

    -- Janela central 11x32 (linhas 10..20, colunas 4..35)
    celula_atual <= matriz_tela(lin_matriz - 10, col_matriz - 4)
                    when (lin_matriz >= 10 and lin_matriz <= 20 and col_matriz >= 4 and col_matriz <= 35)
                    else (PALETA_TITULO & SPRITE_VAZIO);

    id_paleta <= celula_atual(8 downto 6);
    id_sprite <= celula_atual(5 downto 0);

    endereco_rom <= id_sprite & std_logic_vector(v_count(3 downto 0));

    INST_BRAM: rom_sprites port map (
        clka  => clk,
        addra => endereco_rom,
        douta => linha_sprite
    );

    bit_pixel <= linha_sprite(15 - x_interno);

    process(video_on, h_count, id_paleta, bit_pixel, x_interno, y_interno)
        variable v_rgb : tipo_cor_vga;
    begin
        if video_on = '1' then
            if h_count < 8 or h_count >= 632 then
                v_rgb := COR_BEGE;

            else
                -- 1. BARRAS DE ESTATISTICAS: apenas bordas superior e inferior (sem bordas laterais)
                if id_paleta = PALETA_BARRA then
                    if y_interno <= 1 or y_interno >= 14 then
                        v_rgb := COR_BEGE;
                    else
                        v_rgb := COR_VERDE;
                    end if;

                -- 2. CURSOR: borda de 2 pixels na cor de fundo (Bege)
                elsif id_paleta = PALETA_CURSOR and
                      (x_interno <= 1 or x_interno >= 14 or y_interno <= 1 or y_interno >= 14) then
                    v_rgb := COR_BEGE;

                -- 3. DEMAIS CELULAS: borda padrao de 1 pixel na cor de fundo (Bege)
                elsif x_interno = 0 or x_interno = 15 or y_interno = 0 or y_interno = 15 then
                    v_rgb := COR_BEGE;

                -- 4. COR DA LETRA / FUNDO
                elsif bit_pixel = '1' then
                    v_rgb := DICIONARIO_PALETAS(to_integer(unsigned(id_paleta))).cor_letra;
                else
                    v_rgb := DICIONARIO_PALETAS(to_integer(unsigned(id_paleta))).cor_fundo;
                end if;
            end if;

            vga_r <= v_rgb(11 downto 8);
            vga_g <= v_rgb(7 downto 4);
            vga_b <= v_rgb(3 downto 0);
        else
            vga_r <= "0000";
            vga_g <= "0000";
            vga_b <= "0000";
        end if;
    end process;

end Comportamento;
