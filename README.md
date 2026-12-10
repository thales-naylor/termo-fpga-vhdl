# Termo em FPGA (VHDL — Spartan-3AN)

**Trabalho de Sistemas Digitais — Relatório Final (Entregável 3)**

**Integrantes:**
- Luiz Fernando Lisboa
- Thales Naylor
- Gabriel de Santana Cardoso

> **Nota:** o `README.md` e os textos da pasta `docs/` foram escritos completamente por IA a partir dos arquivos VHDL do projeto e das anotações do grupo. O visualizador [`tb/display.html`](tb/display.html) (uma versão modificada do [vhdl-display-simulator](https://github.com/fcayci/vhdl-display-simulator) para carregar vários frames e gerar GIFs) também foi feito completamente por IA, e o simulador em tempo real comentado no relatório foi feito no Craft Anything (aplicativo de vibecoding).

---

## Descrição do Projeto

Implementação completa em hardware (VHDL) do jogo **Termo** (*Wordle* em português) para a placa **Xilinx Spartan-3AN**, utilizando um **teclado PS/2** como entrada e um **monitor VGA 640×480 @ 60 Hz** como saída de vídeo.

O sistema implementa os **três modos** do jogo, que podem ser alternados a qualquer momento pelo teclado:

| Tecla | Modo | Tabuleiros simultâneos | Tentativas | Máscara de vitória |
| :---: | :--- | :---: | :---: | :---: |
| `1` | **Termo** (Clássico) | 1 | 6 | `"0001"` |
| `2` | **Dueto** | 2 | 7 | `"0011"` |
| `3` | **Quarteto** | 4 | 9 | `"1111"` |

### Controles no Teclado PS/2

- **`A`–`Z`**: insere letra na posição atual do cursor e avança automaticamente para a próxima lacuna vazia (*Skipper*).
- **`←` / `→` (ou `Espaço`)**: navega entre as 5 lacunas da palavra atual para editar letras fora de ordem.
- **`Backspace`**: apaga a letra na lacuna atual (ou recua e apaga a anterior, se a atual estiver vazia).
- **`Enter`**: confirma o chute (somente quando as 5 posições estiverem preenchidas).
- **`ESC`**: reinicia a partida sorteando 4 novas palavras-alvo únicas no modo atual.
- **`1` / `2` / `3`**: alterna o modo de jogo e inicia nova partida.

---

### Demonstração (Simulação Integrada — ModelSim + `tb/display.html`)

![Simulação integrada do Top_Level_Termo no modo Quarteto](docs/img/simulacao_quarteto.gif)

---

## Documentação Completa (Relatório Final)

A documentação foi estruturada na pasta [`docs/`](docs/) seguindo os requisitos do relatório final:

1. [**Arquitetura, Diagrama Completo e Módulos**](docs/01-arquitetura-e-modulos.md) — visão geral do hardware, diagrama completo de blocos, comunicação entre módulos, interfaces PS/2 e VGA, pinagem (`.ucf`), arquitetura dupla de memória (`.coe` vs VHDL) e blocos de código comentados.
2. [**Máquinas de Estado (FSMs)**](docs/02-maquinas-de-estado.md) — detalhamento e diagramas de estados de todas as 6 máquinas construídas (`Interface_Teclado`, `Interface_Digitacao`, `Controlador_Geral_Jogo`, `Motor_Jogo`, `Analista_Termo` e `Montador_Matriz`).
3. [**Testes e Simulações**](docs/03-testes-e-simulacoes.md) — validação unitária e integrada no ModelSim (incluindo verificação exaustiva de 59.049 combinações no `Analista_Termo`), visualizador `tb/display.html` (TextIO → PNG/GIF) e simulador interativo em tempo real (GHDL + Verilator + C++).
4. [**Experimentos em Sala e Evolução do Projeto**](docs/04-experimentos-e-evolucao.md) — síntese e *Mapping* no Xilinx ISE para a Spartan-3AN, redução de área de **163% → 63%**, compatibilização VHDL-93 (matriz 3D → vetor 1D), reescrita do driver PS/2 e registro dos testes em placa.

---

## Visão Geral da Arquitetura

```mermaid
flowchart LR
    PS2[Teclado PS/2] -->|ps2_clk, ps2_data| TEC[Interface_Teclado]
    TEC -->|letra, controles, tecla_valida| CTRL[Controlador_Geral_Jogo]

    subgraph MAESTRO [Controlador_Geral_Jogo]
        direction TB
        RNG[Gerador_Aleatorio<br/>LFSR 16-bit] -->|indice 9-bit| CTRL_FSM[FSM Maestro<br/>Sorteio + Pipeline ROM]
        CTRL_FSM -->|endereco| ROM_P[Banco_Palavras<br/>rom_xilinx_palavras]
        ROM_P -->|4 palavras-alvo| MOTOR[Motor_Jogo<br/>4x Analista_Termo]
        DIG[Interface_Digitacao<br/>Cursor + Skipper] -->|chute + confirmar| MOTOR
    end

    CTRL -->|modo, linha, cursor,<br/>historico, vitorias| MONT[Montador_Matriz<br/>Grade 9x32]
    MONT -->|matriz_tela 9x32| VGA[Controlador_VGA<br/>640x480 @ 60Hz]
    ROM_S[(rom_sprites<br/>16x16)] -->|linha_sprite 16-bit| VGA
    VGA -->|HSYNC, VSYNC, RGB 12-bit| MON[Monitor VGA]
```

---

## Estrutura do Repositório

```text
.
├── Top_Level_Termo.ucf        # Pinagem fisica e restricoes eletricas (Spartan-3AN)
├── termo_pkg.vhd              # Tipos, constantes do alfabeto, cores VGA e DICIONARIO_PALETAS
├── top_level.vhd              # Top-level estrutural (Top_Level_Termo)
├── interface_teclado.vhd      # Driver PS/2 Set 2 (dominio unico 50 MHz, registro na soltura)
├── controlador_jogo.vhd       # Maestro: sorteio de 4 alvos unicos, pipeline BRAM e modos
├── gerador_aleatorio.vhd      # LFSR 16-bit rodando continuamente a 50 MHz
├── digitacao.vhd              # Buffer de digitacao, cursor (0..5), Skipper e limpeza temporizada
├── motor_jogo.vhd             # Controle de turnos, 4 Analistas paralelos e historico
├── analista.vhd               # Comparador logico (verdes em paralelo, amarelos sequenciais)
├── montador_matriz.vhd        # Varredura sequencial da grade compacta 9x32
├── controlador_vga.vhd        # Temporizacao VGA 640x480 @ 60Hz e renderizacao de sprites/bordas
├── rom_palavras.vhd           # Modulo Banco_Palavras (instancia rom_xilinx_palavras e separa as 5 letras)
├── banco_palavras.vhd         # [Simulacao] Implementacao comportamental de rom_xilinx_palavras (32 palavras)
├── banco_palavras.coe         # [Xilinx ISE] Inicializacao BRAM com 450 palavras (25 bits cada)
├── rom_sprites.vhd            # [Simulacao] Implementacao comportamental de rom_sprites
├── banco_sprites.vhd          # [Simulacao] Pacote de bitmaps 16x16 (A-Z + vazio)
├── sprites.coe                # [Xilinx ISE] Inicializacao BRAM com 27 sprites (432 x 16 bits)
├── tb/                        # Testbenches do ModelSim e visualizador TextIO (display.html)
└── docs/                      # Relatorio final detalhado e imagens
```

---

## Camada Dupla de Memória (`.coe` no ISE vs VHDL no ModelSim)

O projeto mantém **duas versões compatíveis** para as memórias ROM, usando exatamente os mesmos nomes de `entity` e as mesmas portas (`clka`, `addra`, `douta`). Isso permite sintetizar o projeto completo em BRAM no laboratório (Xilinx ISE) e simular fora do laboratório (ModelSim) sem alterar nenhum módulo de lógica:

| Camada | Entidade instanciada | Síntese no Xilinx ISE (Spartan-3AN) | Simulação no ModelSim |
| :--- | :--- | :--- | :--- |
| **Banco de Palavras** | `rom_xilinx_palavras` *(usada por `Banco_Palavras` em [`rom_palavras.vhd`](rom_palavras.vhd))* | IP Core Block Memory Generator inicializado com [`banco_palavras.coe`](banco_palavras.coe) (**450 palavras** de 25 bits, índices `0..449`) | [`banco_palavras.vhd`](banco_palavras.vhd) — ROM comportamental síncrona em VHDL puro (**32 palavras**, indexadas por `addra(4 downto 0)`) |
| **Banco de Sprites** | `rom_sprites` *(usada por `Controlador_VGA` em [`controlador_vga.vhd`](controlador_vga.vhd))* | IP Core Block Memory Generator inicializado com [`sprites.coe`](sprites.coe) (**432 linhas × 16 bits** = 27 sprites) | [`rom_sprites.vhd`](rom_sprites.vhd) + [`banco_sprites.vhd`](banco_sprites.vhd) — ROM síncrona em VHDL lendo `SPRITES_ROM` |

> **Atenção aos nomes de arquivo no banco de palavras:** [`rom_palavras.vhd`](rom_palavras.vhd) contém a entidade intermediária `Banco_Palavras` (que lê e separa as 5 letras da ROM), enquanto [`banco_palavras.vhd`](banco_palavras.vhd) contém a versão comportamental de simulação da entidade `rom_xilinx_palavras`. Ao sintetizar no **Xilinx ISE**, remova [`banco_palavras.vhd`](banco_palavras.vhd), [`rom_sprites.vhd`](rom_sprites.vhd) e [`banco_sprites.vhd`](banco_sprites.vhd) do projeto e adicione os dois IP Cores gerados a partir dos `.coe`. Ao simular no **ModelSim**, compile os `.vhd` comportamentais e ignore os `.coe`.

---

## Como Compilar / Simular

### Simulação no ModelSim
1. Compile [`termo_pkg.vhd`](termo_pkg.vhd) e [`banco_sprites.vhd`](banco_sprites.vhd) primeiro.
2. Compile os demais `.vhd` da raiz (incluindo [`banco_palavras.vhd`](banco_palavras.vhd) e [`rom_sprites.vhd`](rom_sprites.vhd)).
3. Compile o testbench desejado em [`tb/`](tb/) (ex.: [`tb/tb_toplevel.vhd`](tb/tb_toplevel.vhd) para simular uma partida completa de Quarteto gerando `frame_q0.txt` a `frame_q9.txt`).
4. Para visualizar os arquivos de frame gerados via `TEXTIO`, abra [`tb/display.html`](tb/display.html) no navegador e selecione os `.txt` gerados.

### Síntese no Xilinx ISE (Spartan-3AN)
1. Adicione todos os `.vhd` da raiz **exceto** os arquivos usados apenas para simulação (`banco_palavras.vhd`, `rom_sprites.vhd` e `banco_sprites.vhd`).
2. Gere no CORE Generator (Block Memory Generator — Single Port ROM) os dois núcleos:
   - `rom_xilinx_palavras`: largura 25 bits, profundidade 450 (endereçamento de 9 bits), inicializado com [`banco_palavras.coe`](banco_palavras.coe).
   - `rom_sprites`: largura 16 bits, profundidade 432 (endereçamento de 9 bits), inicializado com [`sprites.coe`](sprites.coe).
3. Adicione [`Top_Level_Termo.ucf`](Top_Level_Termo.ucf) ao projeto e defina `Top_Level_Termo` como módulo topo.
