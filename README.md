# Termo em FPGA (VHDL — Spartan-3AN)

**Trabalho de Sistemas Digitais — Relatório Final (Entregável 3)**

**Integrantes:**
- Luiz Fernando Lisboa
- Thales Naylor
- Gabriel de Santana Cardoso

> **Nota:** o `README.md` e os textos da pasta `docs/` foram escritos por IA a partir dos arquivos VHDL do projeto e das anotações do grupo. O visualizador [`tb/display.html`](tb/display.html) (uma versão modificada do [vhdl-display-simulator](https://github.com/fcayci/vhdl-display-simulator) para carregar vários frames e gerar GIFs) também foi feito completamente por IA, e o simulador em tempo real comentado no relatório foi feito no Craft Anything (aplicativo de vibecoding).

---

## Descrição do Projeto

Implementação em VHDL do jogo **Termo** (*Wordle* em português) na placa **Spartan-3AN** (`xc3s700an-4fgg484`), com **teclado PS/2** na entrada e **monitor VGA 640×480 @ 60 Hz** na saída. A versão final tem **1.024 palavras comuns em português (A–Z)** e **tela de estatísticas por modo** com gráfico de barras proporcional, rodando na placa física com cerca de **87% de ocupação de Slices**.

O jogo tem os **três modos**, que podem ser trocados a qualquer momento pelo teclado:

| Tecla | Modo | Tabuleiros | Tentativas | Máscara de vitória |
| :---: | :--- | :---: | :---: | :---: |
| `1` | **Termo** | 1 | 6 | `"0001"` |
| `2` | **Dueto** | 2 | 7 | `"0011"` |
| `3` | **Quarteto** | 4 | 9 | `"1111"` |

### Controles no Teclado PS/2

- **`A`–`Z`**: coloca a letra na posição do cursor e pula para a próxima lacuna vazia (*Skipper*).
- **`←` / `→` (ou `Espaço`)**: move o cursor entre as 5 posições da palavra.
- **`Backspace`**: apaga a letra atual (ou volta uma casa e apaga a anterior, se a atual estiver vazia).
- **`Enter`**: envia o chute (só funciona quando as 5 letras estão preenchidas).
- **`TAB` ou `4`**: abre ou fecha a janela de **estatísticas** do modo atual (ela também abre sozinha quando a partida acaba).
- **`ESC`**: fecha as estatísticas (se estiverem abertas) e começa uma nova partida sorteando 4 palavras novas, mantendo os contadores acumulados.
- **`1` / `2` / `3`**: troca de modo e inicia nova partida (só o botão físico `rst_btn` da placa zera as estatísticas).

---

### Demonstrações

**Na placa física (Spartan-3AN + VGA + PS/2):**

https://github.com/user-attachments/assets/556bf080-cb80-42af-bb89-1828b7adc9fd

**No simulador em tempo real (GHDL + Verilator + Craft Anything — 3 modos + estatísticas):**

https://github.com/user-attachments/assets/78ad9b57-4435-4db7-9178-1b15ec2eff46

**Simulação integrada no ModelSim + `tb/display.html`:**

![Simulação integrada do Top_Level_Termo no modo Quarteto](docs/img/simulacao_quarteto.gif)

---

## Documentação (Relatório Final)

Os detalhes do projeto estão organizados na pasta [`docs/`](docs/):

1. [**Arquitetura, Diagrama e Módulos**](docs/01-arquitetura-e-modulos.md): diagrama de blocos, comunicação entre módulos, interfaces PS/2 e VGA, pinagem (`.ucf`) e memórias.
2. [**Máquinas de Estado**](docs/02-maquinas-de-estado.md): diagramas e funcionamento das 6 FSMs (`Interface_Teclado`, `Interface_Digitacao`, `Controlador_Geral_Jogo`, `Motor_Jogo`, `Analista_Termo` e `Montador_Matriz`).
3. [**Testes e Simulações**](docs/03-testes-e-simulacoes.md): simulações no ModelSim (incluindo os 59.049 testes do `Analista_Termo`), visualizador `tb/display.html` e simulador em tempo real.
4. [**Experimentos e Evolução do Projeto**](docs/04-experimentos-e-evolucao.md): problemas no ISE (VHDL-93, *Map* de 163% → 63%), expansão para 1.024 palavras e estatísticas (~87%), reescrita do teclado PS/2 e testes na placa.
5. [**Uso de Inteligência Artificial**](docs/05-uso-de-ia.md): onde usamos IA, onde ajudou e onde falhou.

---

## Visão Geral da Arquitetura

```mermaid
flowchart LR
    PS2[Teclado PS/2] -->|ps2_clk, ps2_data| TEC[Interface_Teclado]
    TEC -->|letra, controles 9b,<br/>tecla_valida| CTRL[Controlador_Geral_Jogo]
    TEC -->|controles.stats| POPUP[Controle Popup<br/>Top_Level_Termo]

    subgraph MAESTRO [Controlador_Geral_Jogo]
        direction TB
        RNG[Gerador_Aleatorio<br/>LFSR 16-bit] -->|indice 10-bit| CTRL_FSM[FSM Maestro<br/>Sorteio + Pipeline ROM]
        CTRL_FSM -->|endereco 10-bit| ROM_P[Banco_Palavras<br/>1024 palavras]
        ROM_P -->|4 palavras-alvo| MOTOR[Motor_Jogo<br/>4x Analista_Termo]
        DIG[Interface_Digitacao<br/>Cursor + Skipper] -->|chute + confirmar| MOTOR
    end

    CTRL -->|venceu, perdeu,<br/>modo, linha| STATS[estatisticas<br/>Contadores + Moda]
    CTRL -->|venceu or perdeu| POPUP
    STATS -->|arrays + max| MONT[Montador_Matriz<br/>Grade 11x32 + Popup]
    POPUP -->|mostrar_stats| MONT
    CTRL -->|modo, linha, cursor,<br/>historico, vitorias| MONT
    MONT -->|matriz_tela 11x32 x 9b| VGA[Controlador_VGA<br/>640x480 @ 60Hz]
    ROM_S[(rom_sprites<br/>1024x16 - A-Z, 0-9, :)] -->|linha_sprite 16-bit| VGA
    VGA -->|HSYNC, VSYNC, RGB 12-bit| MON[Monitor VGA]
```

---

## Arquivos do Repositório

```text
.
├── Top_Level_Termo.ucf        # Pinagem fisica da Spartan-3AN
├── termo_pkg.vhd              # Tipos, alfabeto, sprites extras, cores VGA e paletas
├── estatisticas.vhd           # Contadores por tentativa/modo, total e moda
├── top_level.vhd              # Modulo topo + controle automatico/manual das estatisticas
├── interface_teclado.vhd      # Driver PS/2 Set 2 (50 MHz, registro na soltura)
├── controlador_jogo.vhd       # Sorteio de 4 alvos unicos (10 bits), leitura na ROM e modos
├── gerador_aleatorio.vhd      # LFSR de 16 bits rodando a 50 MHz
├── digitacao.vhd              # Palavra sendo digitada, cursor (0..5), Skipper e limpeza
├── motor_jogo.vhd             # Controle de turnos, 4 Analistas em paralelo e historico
├── analista.vhd               # Comparacao de letras (verdes em paralelo, amarelos sequenciais)
├── montador_matriz.vhd        # Varredura da grade 11x32 + janela central de estatisticas
├── controlador_vga.vhd        # Sync VGA 640x480 @ 60Hz, sprites, bordas e barras continuas
├── rom_palavras.vhd           # Banco_Palavras (instancia rom_xilinx_palavras e separa 5 letras)
├── banco_palavras.vhd         # ROM sincrona em VHDL (1.024 palavras A-Z, 2 BRAMs)
├── banco_palavras.coe         # [ISE / CORE Generator] Mesmas 1.024 palavras em .coe
├── rom_sprites.vhd            # ROM sincrona 1D em VHDL (1024 x 16 bits, 1 BRAM)
├── banco_sprites.vhd          # Bitmaps 16x16 (vazio, A-Z, 0-9 e ':')
├── sprites.coe                # [ISE / CORE Generator] Mesmos sprites (1024 x 16) em .coe
├── tb/                        # Testbenches do ModelSim e visualizador display.html
└── docs/                      # Relatorio detalhado e imagens
```

---

## Memórias (VHDL Inferido em BRAM e `.coe`)

As duas ROMs existem em VHDL puro e em `.coe`, com os mesmos nomes de `entity` e portas (`clka`, `addra`, `douta`). Como `banco_palavras.vhd` e `rom_sprites.vhd` usam formato síncrono 1D, o **ISE (XST)** já infere **BRAM física (`RAMB16BWE`)** direto do VHDL, sem precisar do CORE Generator (os `.coe` ficam como opção):

| Memória | Entidade | VHDL (ModelSim e síntese direta no ISE) | `.coe` (opcional via CORE Generator) |
| :--- | :--- | :--- | :--- |
| **Palavras** | `rom_xilinx_palavras` *(em [`rom_palavras.vhd`](rom_palavras.vhd))* | [`banco_palavras.vhd`](banco_palavras.vhd) — **1.024 palavras** de 25 bits (`addra(9 downto 0)`), 2 BRAMs | [`banco_palavras.coe`](banco_palavras.coe) (`Depth = 1024`, `Width = 25`) |
| **Sprites** | `rom_sprites` *(em [`controlador_vga.vhd`](controlador_vga.vhd))* | [`rom_sprites.vhd`](rom_sprites.vhd) + [`banco_sprites.vhd`](banco_sprites.vhd) — `1024 × 16 bits` (vazio, `A`–`Z`, `0`–`9`, `:`), 1 BRAM | [`sprites.coe`](sprites.coe) (`Depth = 1024`, `Width = 16`) |

---

## Como Compilar / Simular

### ModelSim (ou GHDL)
1. Compile [`termo_pkg.vhd`](termo_pkg.vhd), [`estatisticas.vhd`](estatisticas.vhd) e [`banco_sprites.vhd`](banco_sprites.vhd) primeiro.
2. Compile os outros `.vhd` da raiz.
3. Compile o testbench em [`tb/`](tb/) (por exemplo, [`tb/tb_toplevel.vhd`](tb/tb_toplevel.vhd) gera `frame_q0.txt` a `frame_q9.txt` de uma partida de Quarteto).
4. Abra [`tb/display.html`](tb/display.html) no navegador e selecione os `.txt` gerados para ver os frames ou baixar o GIF.

### ISE (Spartan-3AN `xc3s700an-4fgg484`)
- **Direto pelos `.vhd` (inferência automática de BRAM):** crie um projeto novo, adicione os **15 `.vhd`** da raiz e [`Top_Level_Termo.ucf`](Top_Level_Termo.ucf), marque `Top_Level_Termo` como topo e rode *Generate Programming File*.
- **Via CORE Generator (`.coe`):** remova `banco_palavras.vhd`, `rom_sprites.vhd` e `banco_sprites.vhd`, gere os IP Cores `rom_xilinx_palavras` (`25 × 1024` com [`banco_palavras.coe`](banco_palavras.coe)) e `rom_sprites` (`16 × 1024` com [`sprites.coe`](sprites.coe)), adicione [`Top_Level_Termo.ucf`](Top_Level_Termo.ucf) e sintetize `Top_Level_Termo`.
