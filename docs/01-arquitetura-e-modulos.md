# 1. Arquitetura, Diagrama Completo e Módulos

> [← Voltar ao README](../README.md) | [Próximo: Máquinas de Estado →](02-maquinas-de-estado.md)

---

## 1.1. Descrição do Projeto

O projeto implementa em VHDL o jogo **Termo** (*Wordle* em português) na placa **Xilinx Spartan-3AN**, integrando entrada por **teclado PS/2** e saída de vídeo em **VGA (640×480 @ 60 Hz, 12 bits de cor)**.

A arquitetura foi projetada de forma modular e totalmente síncrona em **50 MHz** (com um divisor simples para o *pixel clock* de **25 MHz** no controlador de vídeo), suportando os três modos oficiais:

- **Modo 1 — Termo:** 1 tabuleiro, até 6 tentativas.
- **Modo 2 — Dueto:** 2 tabuleiros simultâneos, até 7 tentativas.
- **Modo 3 — Quarteto:** 4 tabuleiros simultâneos, até 9 tentativas.

---

## 1.2. Diagrama Completo de Funcionamento

O diagrama abaixo mostra a hierarquia de módulos definida em [`top_level.vhd`](../top_level.vhd) e [`controlador_jogo.vhd`](../controlador_jogo.vhd), com os barramentos e sinais trocados entre os módulos internos e as interfaces externas:

```mermaid
flowchart TB
    subgraph EXT_IN ["Entradas Fisicas (Spartan-3AN)"]
        CLK["clk_50mhz (E12)"]
        RST["rst_btn (R13)"]
        PS2["Teclado PS/2<br/>ps2_clk (W12), ps2_data (V11)"]
    end

    subgraph TOP ["Top_Level_Termo (top_level.vhd)"]
        TEC["Interface_Teclado<br/>(interface_teclado.vhd)<br/>Debounce 4us + Serial 11-bit + FSM Break Code"]

        subgraph MAESTRO ["Controlador_Geral_Jogo (controlador_jogo.vhd)"]
            RNG["Gerador_Aleatorio<br/>(gerador_aleatorio.vhd)<br/>LFSR 16-bit @ 50MHz"]
            FSM_M["FSM do Maestro<br/>Sorteio de 4 alvos unicos<br/>Pipeline BRAM + Modos/Reset"]
            ROM_P["Banco_Palavras (rom_palavras.vhd)<br/>instancia rom_xilinx_palavras<br/>(.coe 450 palavras / VHDL 32 palavras)"]
            DIG["Interface_Digitacao<br/>(digitacao.vhd)<br/>Buffer 5 letras + Cursor 0..5 + Skipper"]

            subgraph MOTOR_BLK ["Motor_Jogo (motor_jogo.vhd)"]
                FSM_J["FSM de Turnos<br/>Historico: 9 palavras + 36 analises<br/>vitorias_out(3:0)"]
                AN0["Analista_Termo 0"]
                AN1["Analista_Termo 1"]
                AN2["Analista_Termo 2"]
                AN3["Analista_Termo 3"]
                FSM_J <-->|"iniciar(0..3) / pronto(0..3)<br/>chute, vetor_alvos(0..3) / cores_out"| AN0
                FSM_J <--> AN1
                FSM_J <--> AN2
                FSM_J <--> AN3
            end

            RNG -->|"numero_sorteado (9 bits)"| FSM_M
            FSM_M -->|"gatilho_rng"| RNG
            FSM_M -->|"endereco_requisitado (9 bits)"| ROM_P
            ROM_P -->|"palavra_encontrada (5x5 bits)"| FSM_M
            FSM_M -->|"alvos_sorteados (4 palavras)<br/>modo_atual, rst_subsistemas"| FSM_J
            FSM_M -->|"tecla_valida_filtrada, rst_subsistemas"| DIG
            DIG -->|"chute_atual, confirmar_chute"| FSM_J
        end

        MONT["Montador_Matriz<br/>(montador_matriz.vhd)<br/>Varredura sequencial 9x32<br/>Palette Swapping"]

        VGA["Controlador_VGA<br/>(controlador_vga.vhd)<br/>Divisor 25MHz + Sync 640x480<br/>Offset -8px + Bordas + Dicionario"]

        ROM_S[("rom_sprites<br/>(.coe 27 sprites / VHDL 32 sprites)<br/>16x16 pixels por letra")]

        TEC -->|"fio_letra (5b), fio_controles (8b)<br/>fio_tecla_valida (1b)"| MAESTRO
        MAESTRO -->|"modo_jogo, linha_atual, cursor,<br/>palavra_dig, hist_palavras,<br/>hist_analises, vitorias_in"| MONT
        MONT -->|"fio_matriz_tela (9x32 x 8 bits)"| VGA
        VGA -->|"endereco_rom = id_letra & y_interno (9b)"| ROM_S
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

Todas as conexões físicas com a placa **Spartan-3AN** estão mapeadas em [`Top_Level_Termo.ucf`](../Top_Level_Termo.ucf) utilizando padrão `LVCMOS33`:

| Sinal no `Top_Level_Termo` | Direção | Pino(s) Spartan-3AN | Características Elétricas | Função |
| :--- | :---: | :--- | :--- | :--- |
| `clk_50mhz` | `in` | `E12` | `LVCMOS33` | Clock principal do sistema (50 MHz) |
| `rst_btn` | `in` | `R13` | `LVCMOS33`, `PULLDOWN` | Reset assíncrono físico (ativo em alto) |
| `ps2_clk` | `in` | `W12` | `LVCMOS33`, `DRIVE=8`, `SLEW=SLOW` | Clock serial do teclado PS/2 (~10–20 kHz) |
| `ps2_data` | `in` | `V11` | `LVCMOS33`, `DRIVE=8`, `SLEW=SLOW` | Linha de dados serial do teclado PS/2 |
| `vga_hsync` | `out` | `C11` | `LVCMOS33`, `DRIVE=8`, `SLEW=FAST` | Sincronismo horizontal VGA (ativo em baixo) |
| `vga_vsync` | `out` | `B11` | `LVCMOS33`, `DRIVE=8`, `SLEW=FAST` | Sincronismo vertical VGA (ativo em baixo) |
| `vga_r[3:0]` | `out` | `C8, B8, B3, A3` | `LVCMOS33`, `DRIVE=8`, `SLEW=FAST` | Canal vermelho (4 bits) |
| `vga_g[3:0]` | `out` | `D6, C6, D5, C5` | `LVCMOS33`, `DRIVE=8`, `SLEW=FAST` | Canal verde (4 bits) |
| `vga_b[3:0]` | `out` | `C9, B9, D7, C7` | `LVCMOS33`, `DRIVE=8`, `SLEW=FAST` | Canal azul (4 bits) |

### Protocolo PS/2 (Entrada)
- Pacote serial de **11 bits** por byte (*Scan Code Set 2*): 1 *start bit* (`0`), 8 bits de dados (LSB primeiro), 1 bit de paridade ímpar e 1 *stop bit* (`1`).
- Amostragem realizada na borda de descida de `ps2_clk` já filtrado (debounce de 200 ciclos = **4 µs** a 50 MHz) e detectada de forma síncrona pelo clock de 50 MHz (`deb_ps2_clk_ant = '1' and deb_ps2_clk = '0'`).
- Um temporizador de ociosidade (`CICLO_PAUSA = 3000` ciclos = **60 µs**) reinicia o ponteiro de bits caso um pacote seja interrompido no meio.

### Padrão VGA 640×480 @ 60 Hz (Saída)
- **Pixel Clock:** 25 MHz (obtido por divisão por 2 do clock de 50 MHz).
- **Varredura horizontal:** 800 pixels totais (`0..639` vídeo ativo, pulso `HSYNC = '0'` entre `656` e `751`).
- **Varredura vertical:** 525 linhas totais (`0..479` vídeo ativo, pulso `VSYNC = '0'` entre `490` e `491`).
- **Cor:** 12 bits RGB (`4R, 4G, 4B`), mantidos em zero durante o intervalo de *blanking* (fora da área visível, `video_on = '0'`).

---

## 1.4. Pacote Central e Representação de Dados (`termo_pkg.vhd`)

O arquivo [`termo_pkg.vhd`](../termo_pkg.vhd) centraliza todos os tipos e constantes compartilhados, evitando divergência de barramentos entre módulos:

- **Codificação de letras (`tipo_letra`, 5 bits):** `"00000"` representa lacuna vazia (`LETRA_VAZIA`) e `"00001"` a `"11010"` (1 a 26) representam `A` a `Z`.
- **Controles de teclado (`tipo_controles_teclado`):** registro de 8 sinais de 1 ciclo (`enter`, `backsp`, `esc`, `esquerda`, `direita`, `modo_1`, `modo_2`, `modo_3`).
- **Estados de análise (`tipo_estado_letra`, 2 bits):**
  - `"00"` — `ANALISE_FALTANTE` (cinza/escuro)
  - `"01"` — `ANALISE_NULA` (não avaliada)
  - `"10"` — `ANALISE_DESLOCADA` (amarelo)
  - `"11"` — `ANALISE_CORRETA` (verde)
- **Célula de tela (`tipo_celula_tela`, 8 bits):** junta em 1 byte o código da paleta nos 3 bits mais significativos (`[7:5]`) e o código da letra nos 5 bits menos significativos (`[4:0]`). Assim, o resultado da análise (`2 bits`) vira diretamente o código da paleta apenas colocando `'0'` na frente:

```vhdl
-- Trecho de termo_pkg.vhd: formato da celula e dicionario de paletas (12-bit RGB)
subtype tipo_celula_tela is std_logic_vector(7 downto 0); -- [7:5]=Paleta | [4:0]=Letra

type tipo_grade_jogo is array (0 to 8, 0 to 31) of tipo_celula_tela; -- Grade compacta 9x32

constant DICIONARIO_PALETAS : tipo_banco_paletas := (
    0 => (cor_letra => COR_BRANCO,      cor_fundo => COR_BEGE_ESCURO),      -- "000" Faltante
    2 => (cor_letra => COR_BRANCO,      cor_fundo => COR_AMARELO),          -- "010" Deslocada
    3 => (cor_letra => COR_BRANCO,      cor_fundo => COR_VERDE),            -- "011" Correta
    4 => (cor_letra => COR_BEGE_ESCURO, cor_fundo => COR_BEGE_CLARO),       -- "100" Digitando
    5 => (cor_letra => COR_BRANCO,      cor_fundo => COR_BEGE),             -- "101" Fundo/Titulo
    6 => (cor_letra => COR_BRANCO,      cor_fundo => COR_BEGE_ALTERNATIVO), -- "110" Bloqueado
    7 => (cor_letra => COR_BEGE_ESCURO, cor_fundo => COR_BEGE_CLARO),       -- "111" Cursor
    others => (cor_letra => COR_BRANCO, cor_fundo => COR_BEGE)
);
```

- **Histórico compatível com VHDL-93:** `tipo_vetor_historico_analises` é definido como um vetor linear de 36 elementos (`array (0 to 35) of tipo_analise_palavra`), representando 4 tabuleiros × 9 tentativas via indexação `indice_tabuleiro * 9 + indice_tentativa`.

---

## 1.5. Comunicação e Funcionamento dos Módulos Internos

### 1.5.1. `Top_Level_Termo` ([`top_level.vhd`](../top_level.vhd))
Módulo puramente estrutural que conecta os quatro grandes subsistemas (`Interface_Teclado`, `Controlador_Geral_Jogo`, `Montador_Matriz` e `Controlador_VGA`) compartilhando `clk_50mhz` e `rst_btn`. Os sinais `jogo_vencido` (`fio_venceu`) e `jogo_perdido` (`fio_perdeu`) saem do Maestro e ficam disponíveis no topo para futura sinalização em LEDs ou tela.

### 1.5.2. `Interface_Teclado` ([`interface_teclado.vhd`](../interface_teclado.vhd))
Opera inteiramente no domínio de **50 MHz** em três blocos sequenciais:
1. **Filtro de debounce:** exige `CICLOS_DEB = 200` ciclos consecutivos de sinal estável antes de atualizar `deb_ps2_clk` e `deb_ps2_dados`.
2. **Receptor serial + timeout:** captura os 11 bits na borda de descida do clock PS/2 filtrado (`deb_ps2_clk_ant = '1' and deb_ps2_clk = '0'`), extrai `shift_reg(8 downto 1)` para `scan_code` e emite `byte_pronto` por 1 ciclo. Se o barramento ficar ocioso em nível alto por 3000 ciclos (60 µs), zera `bit_idx`.
3. **Decodificação na soltura:** aguarda `0xF0` (*Break Code*) e decodifica o byte seguinte para `letra_out` ou `controles_out`, emitindo `tecla_valida = '1'` por 1 ciclo apenas se a tecla pertencer ao conjunto do jogo. A barra de espaço (`x"29"`) também é mapeada como `direita` para agilizar o avanço do cursor.

### 1.5.3. `Gerador_Aleatorio` ([`gerador_aleatorio.vhd`](../gerador_aleatorio.vhd))
Implementa um **LFSR de 16 bits** com semente inicial `x"ACE1"` e polinômio de realimentação x¹⁶ + x¹⁴ + x¹³ + x¹¹ + 1. O registrador desloca continuamente em 50 MHz. Como não é possível prever o ciclo exato em que o jogador aperta `ESC` ou troca de modo, esse instante garante um sorteio diferente a cada partida:

```vhdl
-- Trecho de gerador_aleatorio.vhd: LFSR de 16 bits com fatiamento para 9 bits
feedback <= lfsr_reg(15) xor lfsr_reg(13) xor lfsr_reg(12) xor lfsr_reg(10);

process(clk)
begin
    if rising_edge(clk) then
        lfsr_reg <= lfsr_reg(14 downto 0) & feedback;
        if gerar = '1' then
            numero_sorteado <= lfsr_reg(BITS_ENDERECO - 1 downto 0); -- 9 bits (0..511)
        end if;
    end if;
end process;
```

### 1.5.4. `Controlador_Geral_Jogo` ([`controlador_jogo.vhd`](../controlador_jogo.vhd))
Atua como **Maestro** da partida:
- Mantém o `modo_atual` (1, 2 ou 3) e o sinal interno `rst_subsistemas` que reinicia `Interface_Digitacao` e `Motor_Jogo` durante o sorteio.
- Bloqueia o envio de teclas para a digitação enquanto não estiver no estado `JOGANDO` (`tecla_valida_filtrada <= tecla_valida when (estado_atual = JOGANDO) else '0'`).
- Sorteia 4 endereços distintos dentro do limite `MAX_IDX_PALAVRAS = 449` e realiza a leitura em *pipeline* da BRAM (compensando o ciclo de latência da memória síncrona) para preencher `alvos_sorteados(0..3)`.

### 1.5.5. `Interface_Digitacao` ([`digitacao.vhd`](../digitacao.vhd))
Gerencia o buffer de 5 letras (`reg_palavra`) e o ponteiro de cursor (`estado_cursor`, de 0 a 5, onde 5 indica buffer cheio). Implementa:
- **Algoritmo *Skipper*:** após inserir uma letra, busca a próxima lacuna vazia à direita e salta o cursor diretamente para ela (ou para 5 se não restarem lacunas vazias).
- **Deleção inteligente (Backspace):** se `estado_cursor = 5`, recua para 4 e apaga a posição 4; se a lacuna atual já estiver vazia, recua e apaga a anterior; caso contrário, apaga a letra atual mantendo o cursor na posição.
- **Limpeza temporizada pós-Enter:** ao validar que todas as 5 letras são diferentes de `LETRA_VAZIA`, emite `confirmar_chute <= '1'` por 1 ciclo e ativa `aguardando_limpeza` por **64 ciclos** (`cont_limpeza` de 0 a 63) antes de zerar `reg_palavra`. Isso mantém `chute_atual` estável enquanto o `Motor_Jogo` e os `Analista_Termo` registram a palavra.

### 1.5.6. `Motor_Jogo` ([`motor_jogo.vhd`](../motor_jogo.vhd)) e `Analista_Termo` ([`analista.vhd`](../analista.vhd))
- O `Motor_Jogo` configura combinacionalmente `limite_tentativas`, `num_tabuleiros` e `mascara_vitoria` conforme `modo_jogo`, e instancia fisicamente **4 `Analista_Termo` em paralelo** via `for ... generate`.
- A cada `confirmar_chute`, grava o chute no histórico compartilhado (`reg_hist_pal(linha_interna)`) e dispara apenas os analistas dos tabuleiros ativos que ainda não venceram (`j < num_tabuleiros and reg_vitorias(j) = '0'`).
- Cada `Analista_Termo` congela `chute` e `alvo`, avalia as letras corretas (verdes) em **1 ciclo** marcando `alvo_usado(i) <= '1'`, e depois percorre as 5 posições em **5 ciclos** procurando correspondências deslocadas (amarelas) em posições ainda não consumidas (`alvo_usado(j) = '0'`). Essa divisão em duas fases garante contagem exata de letras repetidas.

### 1.5.7. `Montador_Matriz` ([`montador_matriz.vhd`](../montador_matriz.vhd)) e `Controlador_VGA` ([`controlador_vga.vhd`](../controlador_vga.vhd))
Para caber dentro da capacidade da Spartan-3AN, a comunicação entre o montador e o VGA usa uma **grade reduzida de `9 × 32` células** (`tipo_grade_jogo`, 288 células de 8 bits):

- O **`Montador_Matriz`** varre continuamente as 288 posições (`0..8` × `0..31`), mapeando 1, 2 ou 4 tabuleiros simétricos:
  - **Modo 1 (Termo):** colunas `13..17` (linhas `0..5`).
  - **Modo 2 (Dueto):** colunas `8..12` e `18..22` (linhas `0..6`).
  - **Modo 3 (Quarteto):** colunas `0..4`, `9..13`, `18..22` e `27..31` (linhas `0..8`).
- O **`Controlador_VGA`** calcula as coordenadas da grade usando os próprios bits dos contadores (divisão por 16 e resto por 16 sem precisar de divisores em hardware), aplica um deslocamento horizontal de `-8 pixels` para centralizar os tabuleiros e posiciona a grade `9 × 32` na janela central da tela (`lin_matriz` `11..19`, `col_matriz` `4..35`):

```vhdl
-- Trecho de controlador_vga.vhd: fatiamento de coordenadas e acesso a ROM de sprites
x_deslocado <= h_count - 8 when (h_count >= 8 and h_count < 640) else (others => '0');

-- Fatiamento de bits: divisao por 16 (tile) e modulo 16 (pixel interno)
col_matriz <= to_integer(x_deslocado(9 downto 4));
lin_matriz <= to_integer(v_count(9 downto 4)) when (v_count < 480) else 0;
x_interno  <= to_integer(x_deslocado(3 downto 0));
y_interno  <= to_integer(v_count(3 downto 0));

-- Janela central 9x32 (fora dela aplica paleta "101" = fundo bege com letra vazia)
celula_atual <= matriz_tela(lin_matriz - 11, col_matriz - 4)
                when (lin_matriz >= 11 and lin_matriz <= 19 and col_matriz >= 4 and col_matriz <= 35)
                else "10100000";

-- Endereco 9 bits = 5 bits da letra + 4 bits da linha Y do sprite
endereco_rom <= celula_atual(4 downto 0) & std_logic_vector(v_count(3 downto 0));
bit_pixel    <= linha_sprite(15 - x_interno);
```

Na etapa final de cor, o `Controlador_VGA` desenha bordas na cor de fundo (`COR_BEGE`): **2 pixels** ao redor da célula do cursor (`PALETA_CURSOR`) e **1 pixel** ao redor das demais células. Isso destaca a posição atual de digitação sem precisar de sprites extras.

---

## 1.6. Camada Dupla de Memória (`.coe` vs VHDL Comportamental)

Como apenas o **Xilinx ISE** processa arquivos `.coe` via CORE Generator para instanciar Block RAMs na Spartan-3AN, enquanto o **ModelSim** fora do laboratório compila apenas VHDL puro, as memórias foram separadas em duas versões com a mesma interface (mesmo nome de `entity` e mesmas portas):

### Banco de Palavras (`rom_xilinx_palavras`)
O módulo [`rom_palavras.vhd`](../rom_palavras.vhd) define `entity Banco_Palavras`, recebe `endereco_requisitado` (9 bits), consulta `rom_xilinx_palavras` e separa os 25 bits de saída em 5 letras de 5 bits:

```vhdl
-- Trecho de rom_palavras.vhd: desempacotamento da palavra de 25 bits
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

- **Versão Síntese (Xilinx ISE):** [`banco_palavras.coe`](../banco_palavras.coe) inicializa a BRAM `rom_xilinx_palavras` com **450 palavras** de 5 letras (índices `0` a `449`, 25 bits em binário por linha).
- **Versão Simulação (ModelSim):** [`banco_palavras.vhd`](../banco_palavras.vhd) implementa a mesma `entity rom_xilinx_palavras` com 32 palavras constantes em VHDL puro (`TERMO`, `PLACA`, `SALTO`, ..., `TIGRE`), indexadas de forma síncrona por `addra(4 downto 0)`.

### Banco de Sprites (`rom_sprites`)
Instanciada diretamente no [`controlador_vga.vhd`](../controlador_vga.vhd) com portas `clka`, `addra(8 downto 0)` e `douta(15 downto 0)`:

- **Versão Síntese (Xilinx ISE):** [`sprites.coe`](../sprites.coe) inicializa a BRAM `rom_sprites` com **432 linhas × 16 bits** (27 sprites: índice `0` vazio e `1..26` para `A..Z`).
- **Versão Simulação (ModelSim):** [`rom_sprites.vhd`](../rom_sprites.vhd) (`architecture sim`) fatia `addra(8 downto 4)` (letra) e `addra(3 downto 0)` (linha do sprite) para ler de forma síncrona a constante `SPRITES_ROM` definida em [`banco_sprites.vhd`](../banco_sprites.vhd).

---

> [← Voltar ao README](../README.md) | [Próximo: Máquinas de Estado →](02-maquinas-de-estado.md)
