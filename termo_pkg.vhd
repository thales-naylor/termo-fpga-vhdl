library ieee;
use ieee.std_logic_1164.all;

package termo_pkg is

    -- ==========================================
    -- 1. TIPOS BASICOS
    -- ==========================================
    subtype tipo_letra        is std_logic_vector(4 downto 0); -- 0..26 (logica do jogo)
    subtype tipo_sprite_id    is std_logic_vector(5 downto 0); -- 0..63 (A-Z + 0-9 + :)
    subtype tipo_estado_letra is std_logic_vector(1 downto 0);
    subtype tipo_cor_vga      is std_logic_vector(11 downto 0);

    -- ==========================================
    -- 2. CONTROLES DE SISTEMA (Control Path)
    -- ==========================================
    type tipo_controles_teclado is record
        enter    : std_logic;
        backsp   : std_logic;
        esc      : std_logic;
        esquerda : std_logic;
        direita  : std_logic;
        modo_1   : std_logic;
        modo_2   : std_logic;
        modo_3   : std_logic;
        stats    : std_logic; -- Alterna a janela de estatisticas (Tab ou tecla 4)
    end record;

    -- ==========================================
    -- 3. CODIFICACAO DO ALFABETO (Data Path - 5 bits)
    -- ==========================================
    constant LETRA_VAZIA : tipo_letra := "00000"; -- 0
    constant LETRA_A     : tipo_letra := "00001"; -- 1
    constant LETRA_B     : tipo_letra := "00010"; -- 2
    constant LETRA_C     : tipo_letra := "00011"; -- 3
    constant LETRA_D     : tipo_letra := "00100"; -- 4
    constant LETRA_E     : tipo_letra := "00101"; -- 5
    constant LETRA_F     : tipo_letra := "00110"; -- 6
    constant LETRA_G     : tipo_letra := "00111"; -- 7
    constant LETRA_H     : tipo_letra := "01000"; -- 8
    constant LETRA_I     : tipo_letra := "01001"; -- 9
    constant LETRA_J     : tipo_letra := "01010"; -- 10
    constant LETRA_K     : tipo_letra := "01011"; -- 11
    constant LETRA_L     : tipo_letra := "01100"; -- 12
    constant LETRA_M     : tipo_letra := "01101"; -- 13
    constant LETRA_N     : tipo_letra := "01110"; -- 14
    constant LETRA_O     : tipo_letra := "01111"; -- 15
    constant LETRA_P     : tipo_letra := "10000"; -- 16
    constant LETRA_Q     : tipo_letra := "10001"; -- 17
    constant LETRA_R     : tipo_letra := "10010"; -- 18
    constant LETRA_S     : tipo_letra := "10011"; -- 19
    constant LETRA_T     : tipo_letra := "10100"; -- 20
    constant LETRA_U     : tipo_letra := "10101"; -- 21
    constant LETRA_V     : tipo_letra := "10110"; -- 22
    constant LETRA_W     : tipo_letra := "10111"; -- 23
    constant LETRA_X     : tipo_letra := "11000"; -- 24
    constant LETRA_Y     : tipo_letra := "11001"; -- 25
    constant LETRA_Z     : tipo_letra := "11010"; -- 26

    -- Sprites extras (6 bits: 32..41 = digitos 0..9, 42 = ':')
    constant SPRITE_VAZIO       : tipo_sprite_id := "000000"; -- 0
    constant SPRITE_DIGITO_0    : tipo_sprite_id := "100000"; -- 32
    constant SPRITE_DOIS_PONTOS : tipo_sprite_id := "101010"; -- 42

    -- ==========================================
    -- 4. ESTADOS DE ANALISE DA LETRA (2 bits)
    -- ==========================================
    constant ANALISE_FALTANTE  : tipo_estado_letra := "00"; -- Cinza
    constant ANALISE_NULA      : tipo_estado_letra := "01"; -- Vazia
    constant ANALISE_DESLOCADA : tipo_estado_letra := "10"; -- Amarelo
    constant ANALISE_CORRETA   : tipo_estado_letra := "11"; -- Verde

    -- ==========================================
    -- 5. CORES VGA (12 bits: 4R, 4G, 4B)
    -- ==========================================
    constant COR_BEGE             : tipo_cor_vga := x"656";
    constant COR_BEGE_ESCURO      : tipo_cor_vga := x"322";
    constant COR_BEGE_CLARO       : tipo_cor_vga := x"BAA";
    constant COR_BEGE_ALTERNATIVO : tipo_cor_vga := x"544";
    constant COR_BRANCO           : tipo_cor_vga := x"FFF";
    constant COR_AMARELO          : tipo_cor_vga := x"DA6";
    constant COR_VERDE            : tipo_cor_vga := x"3A9";

    -- =========================================================
    -- 6. PALETAS DE CORES E ATRIBUTOS DE TELA
    -- =========================================================
    type tipo_paleta is record
        cor_letra : tipo_cor_vga;
        cor_fundo : tipo_cor_vga;
    end record;

    type tipo_banco_paletas is array (0 to 7) of tipo_paleta;

    constant PALETA_CINZA      : std_logic_vector(2 downto 0) := "000"; -- Faltante / Fundo janela stats
    constant PALETA_BARRA      : std_logic_vector(2 downto 0) := "001"; -- Barra continua de estatisticas (so borda sup/inf)
    constant PALETA_AMARELA    : std_logic_vector(2 downto 0) := "010"; -- Deslocada
    constant PALETA_VERDE      : std_logic_vector(2 downto 0) := "011"; -- Correta
    constant PALETA_DIGITANDO  : std_logic_vector(2 downto 0) := "100"; -- Linha atual
    constant PALETA_TITULO     : std_logic_vector(2 downto 0) := "101"; -- Fundo geral bege
    constant PALETA_BLOQUEADO  : std_logic_vector(2 downto 0) := "110"; -- Lacunas futuras/bloqueadas
    constant PALETA_CURSOR     : std_logic_vector(2 downto 0) := "111"; -- Cursor ativo

    constant DICIONARIO_PALETAS : tipo_banco_paletas := (
        0 => (cor_letra => COR_BRANCO,      cor_fundo => COR_BEGE_ESCURO),      -- Cinza / Popup "000"
        1 => (cor_letra => COR_BRANCO,      cor_fundo => COR_VERDE),            -- Barra continua "001"
        2 => (cor_letra => COR_BRANCO,      cor_fundo => COR_AMARELO),          -- Amarelo "010"
        3 => (cor_letra => COR_BRANCO,      cor_fundo => COR_VERDE),            -- Verde "011"
        4 => (cor_letra => COR_BEGE_ESCURO, cor_fundo => COR_BEGE_CLARO),       -- Digitando "100"
        5 => (cor_letra => COR_BRANCO,      cor_fundo => COR_BEGE),             -- Fundo "101"
        6 => (cor_letra => COR_BRANCO,      cor_fundo => COR_BEGE_ALTERNATIVO), -- Bloqueado "110"
        7 => (cor_letra => COR_BEGE_ESCURO, cor_fundo => COR_BEGE_CLARO)        -- Cursor "111"
    );

    -- ==========================================
    -- 7. ESTRUTURAS DE DADOS DO JOGO
    -- ==========================================
    type tipo_palavra is array (0 to 4) of tipo_letra;
    type tipo_analise_palavra is array (0 to 4) of tipo_estado_letra;
    type tipo_historico_palavras is array (0 to 8) of tipo_palavra;
    type tipo_vetor_alvos is array (0 to 3) of tipo_palavra;
    type tipo_vetor_historico_analises is array (0 to 35) of tipo_analise_palavra;

    constant ANALISE_VITORIA : tipo_analise_palavra := (others => ANALISE_CORRETA);

    -- ==========================================
    -- 8. ESTRUTURAS DE DADOS VISUAIS (Grade 11x32, 9 bits/celula)
    -- ==========================================
    subtype tipo_linha_sprite is std_logic_vector(15 downto 0);

    -- Formato da celula: [8 downto 6] = ID Paleta (3b) | [5 downto 0] = ID Sprite (6b)
    subtype tipo_celula_tela is std_logic_vector(8 downto 0);

    -- 11 linhas (0..10): jogo ocupa linhas 1..9; popup de estatisticas usa linhas 0..10 (cobrindo ate 9 tentativas + X + cabecalho)
    type tipo_grade_jogo is array (0 to 10, 0 to 31) of tipo_celula_tela;

    -- ==========================================
    -- 9. CONFIGURACOES DO BANCO DE PALAVRAS (ROM 1024 palavras)
    -- ==========================================
    constant MAX_IDX_PALAVRAS : integer := 1023;
    constant BITS_ENDERECO    : integer := 10;

    -- ==========================================
    -- 10. TIPOS PARA A ROM DE SPRITES (64 sprites x 16 linhas = 1024 x 16 bits)
    -- ==========================================
    type tipo_rom_sprites_1d is array (0 to 1023) of tipo_linha_sprite;

end package termo_pkg;
