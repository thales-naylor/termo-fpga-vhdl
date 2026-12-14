# 1. Arquitetura, Diagrama e Módulos

> [← Voltar ao README](../README.md) | [Próximo: Máquinas de Estado →](02-maquinas-de-estado.md)

---

## 1.1. Descrição do Projeto

O projeto implementa em VHDL o jogo **Termo** (*Wordle* em português) na placa **Spartan-3AN** (`xc3s700an-4fgg484`), com entrada por **teclado PS/2**, saída de vídeo **VGA (640×480 @ 60 Hz, 12 bits de cor)**, banco de **1.024 palavras comuns em português** e um **módulo de estatísticas** exibido em uma janela no centro da tela.

Todos os módulos rodam em **50 MHz**, com um divisor por 2 para gerar o *pixel clock* de **25 MHz** do VGA. O sistema tem os três modos do jogo:

- **Modo 1 — Termo:** 1 tabuleiro, até 6 tentativas.
- **Modo 2 — Dueto:** 2 tabuleiros ao mesmo tempo, até 7 tentativas.
- **Modo 3 — Quarteto:** 4 tabuleiros ao mesmo tempo, até 9 tentativas.

---

## 1.2. Diagrama Completo

O diagrama abaixo mostra a hierarquia definida em [`top_level.vhd`](../top_level.vhd) e [`controlador_jogo.vhd`](../controlador_jogo.vhd), com os sinais trocados entre os módulos e os pinos externos:

```mermaid
flowchart TB
    subgraph EXT_IN ["Entradas Fisicas (Spartan-3AN)"]
        CLK["clk_50mhz (E12)"]
        RST["rst_btn (R13)"]
        PS2["Teclado PS/2<br/>ps2_clk (W12), ps2_data (V11)"]
    end

    subgraph TOP ["Top_Level_Termo (top_level.vhd)"]
        TEC["Interface_Teclado<br/>(interface_teclado.vhd)<br/>Debounce 4us + Serial 11-bit + FSM Break Code"]

        POPUP["Controle de Exibicao de Estatisticas<br/>fio_fim_jogo = venceu or perdeu<br/>Toggle manual: TAB / '4'"]

        subgraph MAESTRO ["Controlador_Geral_Jogo (controlador_jogo.vhd)"]
            RNG["Gerador_Aleatorio<br/>(gerador_aleatorio.vhd)<br/>LFSR 16-bit @ 50MHz"]
            FSM_M["FSM do Maestro<br/>Sorteio de 4 alvos unicos (10b)<br/>Pipeline BRAM + Modos/Reset"]
            ROM_P["Banco_Palavras (rom_palavras.vhd)<br/>instancia rom_xilinx_palavras<br/>(1.024 palavras / 2 BRAMs)"]
            DIG["Interface_Digitacao<br/>(digitacao.vhd)<br/>Buffer 5 letras + Cursor 0..5 + Skipper"]

            subgraph MOTOR_BLK ["Motor_Jogo (motor_jogo.vhd)"]
                FSM_J["FSM de Turnos<br/>Historico: 9 palavras + 36 analises<br/>vitorias_out(3:0), venceu, perdeu"]
                AN0["Analista_Termo 0"]
                AN1["Analista_Termo 1"]
                AN2["Analista_Termo 2"]
                AN3["Analista_Termo 3"]
                FSM_J <-->|"iniciar(0..3) / pronto(0..3)<br/>chute, vetor_alvos(0..3) / cores_out"| AN0
                FSM_J <--> AN1
                FSM_J <--> AN2
                FSM_J <--> AN3
            end

            RNG -->|"numero_sorteado (10 bits)"| FSM_M
            FSM_M -->|"gatilho_rng"| RNG
            FSM_M -->|"endereco_requisitado (10 bits)"| ROM_P
            ROM_P -->|"palavra_encontrada (5x5 bits)"| FSM_M
            FSM_M -->|"alvos_sorteados (4 palavras)<br/>modo_atual, rst_subsistemas"| FSM_J
            FSM_M -->|"controles_in, tecla_valida_filtrada"| DIG
            DIG -->|"chute_atual, confirmar_chute"| FSM_J
        end

        STATS["estatisticas<br/>(estatisticas.vhd)<br/>Contadores 0..99 + Total + Moda<br/>(Reset apenas por rst_btn)"]

        MONT["Montador_Matriz<br/>(montador_matriz.vhd)<br/>Varredura 11x32 + Overlay Stats<br/>Palette Swapping + Barras sem divisao"]

        VGA["Controlador_VGA<br/>(controlador_vga.vhd)<br/>Divisor 25MHz + Sync 640x480<br/>Offset -8px + Bordas + Barras Continuas"]

        ROM_S[("rom_sprites<br/>(1024 x 16 bits / 1 BRAM)<br/>A-Z, 0-9, ':' e vazio")]

        TEC -->|"fio_letra (5b), fio_controles (9b)<br/>fio_tecla_jogo"| MAESTRO
        TEC -->|"fio_controles.stats, fio_tecla_valida"| POPUP
        MAESTRO -->|"fio_venceu, fio_perdeu,<br/>modo_jogo, linha_atual"| STATS
        MAESTRO -->|"fio_venceu, fio_perdeu"| POPUP
        POPUP -->|"reg_mostrar_stats"| MONT
        STATS -->|"arrays (Termo/Dueto/Quarteto)<br/>max_termo/dueto/quarteto"| MONT
        MAESTRO -->|"modo_jogo, linha_atual, cursor,<br/>palavra_dig, hist_palavras,<br/>hist_analises, vitorias_in"| MONT
        MONT -->|"fio_matriz_tela (11x32 x 9 bits)"| VGA
        VGA -->|"endereco_rom = id_sprite & y_interno (10b)"| ROM_S
        ROM_S -->|"linha_sprite (16 bits)"| VGA
    end

    subgraph EXT_OUT ["Saida Fisica (Monitor VGA)"]
        MON["Monitor VGA 640x480 @ 60Hz<br/>vga_hsync, vga_vsync, vga_r/g/b (4 bits cada)"]
    end

    PS2 --> TEC
    CLK -.-> TOP
    RST -.-> TOP
    VGA --> MON
```

---

## 1.3. Interfaces de Entrada/Saída e Pinagem (`.ucf`)

As conexões físicas da **Spartan-3AN** ficam em [`Top_Level_Termo.ucf`](../Top_Level_Termo.ucf) (`LVCMOS33`):

| Sinal no `Top_Level_Termo` | Direção | Pino(s) Spartan-3AN | Restrições | Função |
| :--- | :---: | :--- | :--- | :--- |
| `clk_50mhz` | `in` | `E12` | `LVCMOS33` | Clock principal (50 MHz) |
| `rst_btn` | `in` | `R13` | `LVCMOS33`, `PULLDOWN` | Reset físico (zera jogo e estatísticas) |
| `ps2_clk` | `in` | `W12` | `LVCMOS33`, `DRIVE=8`, `SLEW=SLOW` | Clock serial do teclado PS/2 (~10–20 kHz) |
| `ps2_data` | `in` | `V11` | `LVCMOS33`, `DRIVE=8`, `SLEW=SLOW` | Dados seriais do teclado PS/2 |
| `vga_hsync` | `out` | `C11` | `LVCMOS33`, `DRIVE=8`, `SLEW=FAST` | Sincronismo horizontal VGA (ativo em baixo) |
| `vga_vsync` | `out` | `B11` | `LVCMOS33`, `DRIVE=8`, `SLEW=FAST` | Sincronismo vertical VGA (ativo em baixo) |
| `vga_r[3:0]` | `out` | `C8, B8, B3, A3` | `LVCMOS33`, `DRIVE=8`, `SLEW=FAST` | Canal vermelho (4 bits) |
| `vga_g[3:0]` | `out` | `D6, C6, D5, C5` | `LVCMOS33`, `DRIVE=8`, `SLEW=FAST` | Canal verde (4 bits) |
| `vga_b[3:0]` | `out` | `C9, B9, D7, C7` | `LVCMOS33`, `DRIVE=8`, `SLEW=FAST` | Canal azul (4 bits) |

### Teclado PS/2 (Entrada)
- Pacote serial de **11 bits** (*Scan Code Set 2*): 1 *start bit* (`0`), 8 bits de dados (LSB primeiro), 1 bit de paridade ímpar e 1 *stop bit* (`1`).
- Leitura feita na borda de descida de `ps2_clk` já filtrado (debounce de 200 ciclos = **4 µs** em 50 MHz), detectada de forma síncrona (`deb_ps2_clk_ant = '1' and deb_ps2_clk = '0'`).
- Um contador de pausa (`CICLO_PAUSA = 3000` ciclos = **60 µs**) zera o índice de bits se um pacote for interrompido.

### Saída VGA 640×480 @ 60 Hz
- **Pixel Clock:** 25 MHz (clock de 50 MHz dividido por 2).
- **Horizontal:** 800 pixels (`0..639` visíveis, `HSYNC = '0'` entre `656` e `751`).
- **Vertical:** 525 linhas (`0..479` visíveis, `VSYNC = '0'` entre `490` e `491`).
- **Cor:** 12 bits RGB (`4R, 4G, 4B`), zerados no intervalo de *blanking* (`video_on = '0'`).

---

## 1.4. Pacote Central (`termo_pkg.vhd`)

O arquivo [`termo_pkg.vhd`](../termo_pkg.vhd) reúne os tipos e constantes usados nos outros arquivos:

- **Letras (`tipo_letra`, 5 bits):** `"00000"` = vazio (`LETRA_VAZIA`) e `1..26` = `A`–`Z`.
- **Sprites (`tipo_sprite_id`, 6 bits):** permite até 64 sprites (`0` = vazio, `1..26` = `A`–`Z`, `32..41` = `0`–`9`, `42` = `:`).
- **Controles de teclado (`tipo_controles_teclado`):** registro de 9 pulsos de 1 ciclo (`enter`, `backsp`, `esc`, `esquerda`, `direita`, `modo_1`, `modo_2`, `modo_3` e `stats` para `TAB`/`4`).
- **Estados de análise (`tipo_estado_letra`, 2 bits):**
  - `"00"` — `ANALISE_FALTANTE` (cinza)
  - `"01"` — `ANALISE_NULA` (não avaliada)
  - `"10"` — `ANALISE_DESLOCADA` (amarelo)
  - `"11"` — `ANALISE_CORRETA` (verde)
- **Célula de tela (`tipo_celula_tela`, 9 bits):** junta 3 bits de paleta (`[8:6]`) e 6 bits de sprite (`[5:0]`). Com isso, o código da análise (`2 bits`) vira a paleta colocando `'0'` na frente, e a letra (`5 bits`) vira sprite também colocando `'0'` na frente:

```vhdl
-- Trecho de termo_pkg.vhd: celula (9 bits), grade 11x32 e paletas
subtype tipo_celula_tela is std_logic_vector(8 downto 0); -- [8:6]=Paleta | [5:0]=Sprite

type tipo_grade_jogo is array (0 to 10, 0 to 31) of tipo_celula_tela; -- Grade 11x32

constant DICIONARIO_PALETAS : tipo_banco_paletas := (
    0 => (cor_letra => COR_BRANCO,      cor_fundo => COR_BEGE_ESCURO),      -- "000" Faltante
    1 => (cor_letra => COR_BRANCO,      cor_fundo => COR_VERDE),            -- "001" Barra continua
    2 => (cor_letra => COR_BRANCO,      cor_fundo => COR_AMARELO),          -- "010" Deslocada
    3 => (cor_letra => COR_BRANCO,      cor_fundo => COR_VERDE),            -- "011" Correta
    4 => (cor_letra => COR_BEGE_ESCURO, cor_fundo => COR_BEGE_CLARO),       -- "100" Digitando
    5 => (cor_letra => COR_BRANCO,      cor_fundo => COR_BEGE),             -- "101" Fundo / Stats
    6 => (cor_letra => COR_BRANCO,      cor_fundo => COR_BEGE_ALTERNATIVO), -- "110" Bloqueado
    7 => (cor_letra => COR_BEGE_ESCURO, cor_fundo => COR_BEGE_CLARO)        -- "111" Cursor
);
```

- **Histórico em VHDL-93:** `tipo_vetor_historico_analises` é um vetor de 36 posições (`0 to 35`) para 4 tabuleiros × 9 tentativas.
- **Banco de palavras:** `BITS_ENDERECO = 10` e `MAX_IDX_PALAVRAS = 1023` (1.024 palavras).

---

## 1.5. Módulos Internos

### 1.5.1. `Top_Level_Termo` ([`top_level.vhd`](../top_level.vhd))
Liga os cinco blocos principais (`Interface_Teclado`, `Controlador_Geral_Jogo`, `estatisticas`, `Montador_Matriz` e `Controlador_VGA`) e controla a janela de estatísticas:
- Detecta a borda de subida de `fio_fim_jogo <= fio_venceu or fio_perdeu` para **abrir a janela de estatísticas automaticamente** quando a partida termina.
- Permite abrir/fechar manualmente com `TAB` ou `4` (`fio_controles.stats`), e fecha ao apertar `ESC` ou trocar de modo (`1`/`2`/`3`).
- Com a janela aberta (`reg_mostrar_stats = '1'`), bloqueia digitação no tabuleiro via `fio_tecla_jogo`, deixando passar só `ESC` e `1`/`2`/`3`.
- Liga o reset de `estatisticas` apenas no `rst_btn` físico para não perder a contagem entre partidas.

### 1.5.2. `Interface_Teclado` ([`interface_teclado.vhd`](../interface_teclado.vhd))
Roda toda em **50 MHz** em três processos:
1. **Debounce:** espera `CICLOS_DEB = 200` ciclos seguidos de sinal estável antes de atualizar `deb_ps2_clk` e `deb_ps2_dados`.
2. **Receptor serial + timeout:** captura os 11 bits na borda de descida de `deb_ps2_clk`, tira `shift_reg(8 downto 1)` para `scan_code` e pulsa `byte_pronto`. Se ficar ocioso por 3000 ciclos (60 µs), zera `bit_idx`.
3. **Decodificação na soltura:** espera `0xF0` (*Break Code*) e decodifica o byte seguinte para `letra_out` ou `controles_out` (incluindo `controles_out.stats` para `TAB = x"0D"` ou `'4' = x"25"`), emitindo `tecla_valida = '1'` por 1 ciclo. A barra de espaço (`x"29"`) também funciona como `direita`.

### 1.5.3. `Gerador_Aleatorio` ([`gerador_aleatorio.vhd`](../gerador_aleatorio.vhd))
**LFSR de 16 bits** com semente `x"ACE1"` e polinômio x¹⁶ + x¹⁴ + x¹³ + x¹¹ + 1, deslocando sem parar a 50 MHz. Como o instante em que o jogador aperta `ESC` ou muda de modo varia a cada partida, o valor lido dos 10 bits inferiores muda de forma imprevisível:

```vhdl
-- Trecho de gerador_aleatorio.vhd: LFSR de 16 bits gerando endereco de 10 bits
feedback <= lfsr_reg(15) xor lfsr_reg(13) xor lfsr_reg(12) xor lfsr_reg(10);

process(clk)
begin
    if rising_edge(clk) then
        lfsr_reg <= lfsr_reg(14 downto 0) & feedback;
        if gerar = '1' then
            numero_sorteado <= lfsr_reg(BITS_ENDERECO - 1 downto 0); -- 10 bits (0..1023)
        end if;
    end if;
end process;
```

### 1.5.4. `Controlador_Geral_Jogo` ([`controlador_jogo.vhd`](../controlador_jogo.vhd))
Coordena a partida:
- Guarda `modo_atual` (1, 2 ou 3) e usa `rst_subsistemas` para resetar `Interface_Digitacao` e `Motor_Jogo` durante o sorteio.
- Só deixa teclas chegarem à digitação no estado `JOGANDO` (`tecla_valida_filtrada`).
- Sorteia 4 índices diferentes até `MAX_IDX_PALAVRAS = 1023` e lê as 4 palavras em *pipeline* na BRAM (compensando o 1 ciclo de atraso da memória síncrona).

### 1.5.5. `Interface_Digitacao` ([`digitacao.vhd`](../digitacao.vhd))
Controla a palavra sendo digitada (`reg_palavra`, 5 letras) e a posição do cursor (`estado_cursor`, `0..4` nas lacunas e `5` quando está cheia):
- ***Skipper*:** ao digitar uma letra, pula direto para a próxima lacuna vazia à direita (ou para `5` se todas estiverem preenchidas).
- **`Backspace`:** se `estado_cursor = 5`, volta para 4 e apaga a letra 4; se a casa atual estiver vazia, volta e apaga a anterior; senão apaga a atual sem mover o cursor.
- **Espera após `Enter`:** só dispara `confirmar_chute` com as 5 letras preenchidas e segura `reg_palavra` por **64 ciclos** (`aguardando_limpeza`) antes de limpar, para o `Motor_Jogo` e os `Analista_Termo` lerem o chute com folga.

### 1.5.6. `Motor_Jogo` ([`motor_jogo.vhd`](../motor_jogo.vhd)) e `Analista_Termo` ([`analista.vhd`](../analista.vhd))
- O `Motor_Jogo` define `limite_tentativas`, `num_tabuleiros` e `mascara_vitoria` conforme `modo_jogo` e instancia **4 `Analista_Termo` em paralelo** com `for ... generate`.
- A cada chute, grava a palavra em `reg_hist_pal(linha_interna)` e dispara só os analistas dos tabuleiros ativos que ainda não venceram.
- Cada `Analista_Termo` congela `chute` e `alvo`, marca primeiro as letras verdes em **1 ciclo** (`alvo_usado(i) <= '1'`) e depois percorre as 5 posições em **5 ciclos** procurando amarelas nas posições ainda livres (`alvo_usado(j) = '0'`), evitando erro com letras repetidas.

### 1.5.7. `estatisticas` ([`estatisticas.vhd`](../estatisticas.vhd))
Guarda o histórico de vitórias e derrotas separado por modo (`estatisticas_pkg`):
- Contadores de 7 bits (`unsigned(6 downto 0)`, com limite em `99` para caber em 2 dígitos).
- Cada array tem vitórias por tentativa, derrotas (`X`) e uma **posição extra no final** para o total de partidas (`array_termo_t` 0..7, `array_dueto_t` 0..8, `array_quarteto_t` 0..10).
- Detecta a borda de subida de `fim_jogo <= flag_vitoria or flag_derrota` para contar uma única vez no fim da partida (usando `tentativa_atual - 1`, já que `linha_atual_out` já foi incrementada em `AVALIA_TURNO`).
- Atualiza registradores com a **moda** (`max_termo_out`, `max_dueto_out`, `max_quarteto_out`) a cada partida, evitando varredura extra no montador.

### 1.5.8. `Montador_Matriz` ([`montador_matriz.vhd`](../montador_matriz.vhd)) e `Controlador_VGA` ([`controlador_vga.vhd`](../controlador_vga.vhd))
A matriz entre os dois módulos é uma **grade `11 × 32` de células de 9 bits** (`tipo_grade_jogo`, 352 células):

- **Tabuleiros (linhas `1..9`):**
  - **Termo:** colunas `13..17` (6 linhas).
  - **Dueto:** colunas `8..12` e `18..22` (7 linhas).
  - **Quarteto:** colunas `0..4`, `9..13`, `18..22` e `27..31` (9 linhas).
- **Janela de estatísticas (`mostrar_stats = '1'`):**
  - Fica centralizada nas **colunas `8..23`** com `PALETA_TITULO` (fundo bege liso, texto branco), deixando os tabuleiros das pontas visíveis no Quarteto.
  - A altura muda conforme o modo (`linhas 1..8` no Termo, `1..9` no Dueto e `0..10` no Quarteto), mostrando nome do modo + `T:XX`, linhas `1..N` e `X` (derrotas).
  - **Barras proporcionais sem divisão:** a moda ocupa **10 blocos**; as demais têm tamanho arredondado `k` (1..10) por comparação inteira (`20 * val >= (2k - 1) * max`), com mínimo de 1 bloco se a contagem for `> 0`. A separação em dezena e unidade (`split_dec`) usa comparações simples sem `/` nem `mod`.
- **Renderização no `Controlador_VGA`:**
  - Extrai linha/coluna e pixel interno direto dos bits de `h_count` e `v_count`, aplica offset de `-8 pixels` e posiciona a grade `11 × 32` no centro (`lin_matriz` `10..20`, `col_matriz` `4..35`).
  - Usa **Palette Swapping** e regras de borda em `COR_BEGE`:
    - **`PALETA_BARRA = "001"`:** só bordas superior e inferior (`y_interno <= 1` ou `>= 14`), formando barras verdes contínuas.
    - **`PALETA_CURSOR = "111"`:** borda de **2 pixels**.
    - **Outras células:** borda de **1 pixel**.

```vhdl
-- Trecho de controlador_vga.vhd: janela 11x32, ROM de sprites 10b e barras continuas
celula_atual <= matriz_tela(lin_matriz - 10, col_matriz - 4)
                when (lin_matriz >= 10 and lin_matriz <= 20 and col_matriz >= 4 and col_matriz <= 35)
                else (PALETA_TITULO & SPRITE_VAZIO);

id_paleta    <= celula_atual(8 downto 6);
id_sprite    <= celula_atual(5 downto 0);
endereco_rom <= id_sprite & std_logic_vector(v_count(3 downto 0)); -- 10 bits (1024 linhas)

if id_paleta = PALETA_BARRA then
    if y_interno <= 1 or y_interno >= 14 then
        v_rgb := COR_BEGE;
    else
        v_rgb := COR_VERDE;
    end if;
```

---

## 1.6. Memórias (BRAM em VHDL e `.coe`)

No início, usávamos 32 palavras em VHDL no ModelSim e 450 em `.coe` no ISE. Vendo os relatórios do ISE, confirmamos que o XST infere **BRAM física (`RAMB16BWE`)** direto de ROMs síncronas 1D em VHDL puro, então passamos a usar o mesmo conteúdo completo na simulação e na síntese (mantendo os `.coe` equivalentes):

### Banco de Palavras (`rom_xilinx_palavras`)
[`rom_palavras.vhd`](../rom_palavras.vhd) define `Banco_Palavras`, lê `rom_xilinx_palavras` (10 bits de endereço) e divide os 25 bits de saída em 5 letras de 5 bits:

```vhdl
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
```

- **1.024 palavras comuns de 5 letras** (`A`–`Z`, sem acentos/ç), em **2 BRAMs** (`10%` das 20 da placa) e **0 Slices extras** ([`banco_palavras.vhd`](../banco_palavras.vhd) e [`banco_palavras.coe`](../banco_palavras.coe)).

### Banco de Sprites (`rom_sprites`)
Instanciada no [`controlador_vga.vhd`](../controlador_vga.vhd) (`clka`, `addra(9 downto 0)`, `douta(15 downto 0)`):

- **1.024 linhas × 16 bits** (64 sprites: vazio, `A`–`Z`, `0`–`9` e `:`), em **1 BRAM** ([`rom_sprites.vhd`](../rom_sprites.vhd) + [`banco_sprites.vhd`](../banco_sprites.vhd) e [`sprites.coe`](../sprites.coe)).

---

> [← Voltar ao README](../README.md) | [Próximo: Máquinas de Estado →](02-maquinas-de-estado.md)
