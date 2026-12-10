# 3. Testes e Simulações Realizados

> [← Anterior: Máquinas de Estado](02-maquinas-de-estado.md) | [Voltar ao README](../README.md) | [Próximo: Experimentos em Sala →](04-experimentos-e-evolucao.md)

A verificação do projeto foi conduzida em três camadas complementares: **testes unitários no ModelSim**, **testes integrados com exportação de vídeo via `TEXTIO`** e **simulação interativa em tempo real** compilada via GHDL + Verilator.

---

## 3.1. Testes Unitários no ModelSim

### 3.1.1. `Interface_Digitacao` — [`tb/tb_digitacao.vhd`](../tb/tb_digitacao.vhd)
O testbench adiciona sinais auxiliares (`to_char`) para exibir diretamente as letras e a string formada na forma de onda do ModelSim, validando:
1. Rejeição do `Enter` com palavra incompleta (`"PO___"`).
2. `Backspace` seguido de preenchimento completo (`"PLACA"`), ignorando a 6ª letra no estado de transbordo (`cursor = 5`) e limpando com `ESC`.
3. Preenchimento fora de ordem (`"TERMO"`) com navegação pelas setas e salto automático do cursor (*Skipper*) para a última lacuna vazia.
4. `Backspace` no meio da palavra, apagando a letra atual sem deslocar o cursor.

![Simulação de Interface_Digitacao no ModelSim](img/sim_digitacao.png)

### 3.1.2. `Analista_Termo` — Validação Exaustiva (59.049 Combinações)
Para garantir que o tratamento de letras repetidas não apresentasse nenhum caso de borda incorreto, foi gerado um conjunto exaustivo de **$3^{10} = 59.049$ vetores de teste** — todas as combinações possíveis de pares *(chute, alvo)* de 5 letras em um alfabeto reduzido `{A, B, C}`, suficiente para exercitar todas as multiplicidades de repetição.

As saídas esperadas foram produzidas por um *golden model* em Python (conferido contra outras três implementações independentes) e comparadas automaticamente no ModelSim via `TEXTIO`. O módulo concluiu todos os **59.049 testes com 0 falhas**:

![Resultado da validação exaustiva do Analista_Termo no ModelSim](img/sim_analista_59k.png)

### 3.1.3. `Gerador_Aleatorio` — [`tb/tb_gerador_aleatorio.vhd`](../tb/tb_gerador_aleatorio.vhd)
Verificou a geração de índices de 9 bits sob pulsos rápidos de `gerar` (1 ciclo em alto, 1 em baixo) e leitura contínua em *burst* por 15 ciclos, confirmando ausência de padrões repetitivos perceptíveis mesmo entre leituras consecutivas.

![Forma de onda do Gerador_Aleatorio no ModelSim](img/sim_gerador_aleatorio.png)

### 3.1.4. `Interface_Teclado` — [`tb/tb_interface_teclado.vhd`](../tb/tb_interface_teclado.vhd)
Após a reescrita do driver PS/2 para operar por *Break Code* (`0xF0`) em domínio único de 50 MHz, o módulo foi submetido a sete fases de teste em protocolo PS/2 real (20 kHz, 11 bits com paridade ímpar):
1. **Ruído em repouso:** injeção de pulsos curtos de 800 ns (< 4 µs do debounce), confirmando rejeição total.
2. ***Typematic Repeat*:** envio de 3 *Make Codes* consecutivos da letra `'A'` (`0x1C`) seguidos de `0xF0 0x1C`, gerando exatamente **1 pulso** de `tecla_valida`.
3. ***Rollover* (teclas simultâneas):** pressionamento de `'M'` (`0x3A`) e `'O'` (`0x44`) simultaneamente, soltando `'O'` e depois `'M'` — ambos os caracteres foram registrados corretamente sem travamento.
4. **Teclas estendidas (`0xE0`):** setas esquerda (`0x6B`) e direita (`0x74`), confirmando descarte transparente do prefixo `0xE0`.
5. **Tecla não mapeada + ruído:** `Shift` (`0x12`) intercalado com trepidação, sem gerar pulso espúrio.
6. **Comando `Enter` (`0x5A`)** e **digitação repetida da mesma letra (`'S'` duas vezes)**, validando dois pulsos distintos.

---

## 3.2. Testes Visuais (VGA) e Integração Completa via `TEXTIO`

Para auditar o sinal VGA sem depender da placa física, os testbenches gravam os pixels ativos (`640 × 480`) em arquivos `.txt` (RGB hexadecimal de 24 bits por linha) usando `STD.TEXTIO`.

### Visualizador `tb/display.html`
Para visualizar os frames gerados pelo ModelSim sem depender de ferramentas externas, fizemos com IA uma versão modificada do [`fcayci/vhdl-display-simulator`](https://github.com/fcayci/vhdl-display-simulator) em [`tb/display.html`](../tb/display.html). Ela roda direto no navegador e permite:
- Carregar vários arquivos `rgb.txt` de uma vez na ordem certa (`frame_q0.txt` .. `frame_q9.txt`).
- Navegar frame por frame em `<canvas>` com `image-rendering: pixelated`.
- Gerar e baixar um GIF animado (codificador GIF89a com LZW em JavaScript) direto a partir dos frames simulados.

### Validação de Sprites e Paletas
Teste isolado do `Controlador_VGA` ([`tb/legado/demonstracao_tb.vhd`](../tb/legado/demonstracao_tb.vhd)) exibindo os 27 sprites (vazio + `A`–`Z`) em todas as 7 paletas definidas em `DICIONARIO_PALETAS` — incluindo o efeito de borda de 2 pixels na linha da `PALETA_CURSOR` (6ª linha):

![Teste de renderização do alfabeto A-Z nas 7 paletas VGA](img/vga_paletas_alfabeto.png)

### Simulação dos 3 Modos (Termo, Dueto e Quarteto)
As capturas abaixo foram geradas a partir de [`tb/legado/tb_visual.vhd`](../tb/legado/tb_visual.vhd), validando o layout simétrico dos tabuleiros, o *palette swapping* de histórico/digitação/cursor e o bloqueio de tabuleiros já vencidos nos modos Dueto e Quarteto:

> **Nota sobre a revisão exibida:** estas três capturas correspondem à revisão intermediária (`40 × 30`), que ainda incluía o cabeçalho textual (`TERMO` / `DUETO` / `QUARTETO`). Na versão final otimizada para caber na Spartan-3AN (`9 × 32`), o cabeçalho foi removido mantendo exatamente a mesma geometria dos tabuleiros e paletas (ver [Seção 4.3](04-experimentos-e-evolucao.md#43-otimização-da-matriz-de-vídeo-no-mapping-do-ise-163--63)).

| Modo Termo (1 tabuleiro) | Modo Dueto (2 tabuleiros) | Modo Quarteto (4 tabuleiros) |
| :---: | :---: | :---: |
| ![Simulação VGA - Modo Termo](img/vga_sim_termo.png) | ![Simulação VGA - Modo Dueto](img/vga_sim_dueto.png) | ![Simulação VGA - Modo Quarteto](img/vga_sim_quarteto.png) |

### Simulação Integrada do `Top_Level_Termo` — [`tb/tb_toplevel.vhd`](../tb/tb_toplevel.vhd)
Na etapa final de integração, o [`tb/tb_toplevel.vhd`](../tb/tb_toplevel.vhd) instanciou o `Top_Level_Termo` completo (com as ROMs comportamentais em VHDL) e executou uma partida assíncrona completa no **modo Quarteto** via protocolo PS/2 (selecionando o modo com a tecla `'3'` e digitando 9 palavras de 5 letras + `Enter`), exportando `frame_q0.txt` até `frame_q9.txt` e montando a animação frame a frame abaixo no [`tb/display.html`](../tb/display.html):

![Simulação integrada do Top_Level_Termo no modo Quarteto (ModelSim + display.html)](img/simulacao_quarteto.gif)

---

## 3.3. Simulador Interativo em Tempo Real (Verilator + Craft Anything)

Como o ModelSim leva vários minutos para simular alguns quadros VGA em tempo de simulação (25 MHz / 50 MHz), dificultando testar a jogabilidade livremente fora do laboratório, montamos um **simulador interativo em tempo real** da nossa própria arquitetura VHDL (mantido fora do repositório por conter binários locais e código auxiliar de host).

Esse simulador foi feito usando o **Craft Anything** (aplicativo de vibecoding) e IA para compilar o nosso projeto VHDL em C++ e rodar com interface interativa:
1. **Síntese para Verilog (GHDL):** o próprio código VHDL do `Top_Level_Termo` (usando `banco_palavras.vhd` e `rom_sprites.vhd`) é sintetizado via `ghdl --synth --std=08 --out=verilog`.
2. **Compilação para C++ (Verilator):** o Verilog gerado é compilado em um executável nativo C++ (`VTop_Level_Termo`), acelerando a simulação em ordens de grandeza em relação ao simulador de eventos.
3. **Overrides exclusivos de simulação:** apenas para aumentar o FPS da simulação sem modificar os arquivos originais do projeto, o build substitui `Controlador_VGA` por uma varredura compacta sem *porches* longos (`643 × 483` direto em 50 MHz) e `Interface_Teclado` por uma versão sem o atraso de debounce.
4. **API HTTP local (`:8080`):** o binário C++ expõe o *framebuffer* VGA (`/api/frame`), injeção de *scan codes* PS/2 (`/api/key`) e controle de reset (`/api/pin`, `/api/control`), permitindo jogar os modos Termo, Dueto e Quarteto em tempo real com o teclado do computador.

> **Vídeo de demonstração no simulador em tempo real:**
> *(A ser anexado após a gravação no simulador.)*

---

> [← Anterior: Máquinas de Estado](02-maquinas-de-estado.md) | [Voltar ao README](../README.md) | [Próximo: Experimentos em Sala →](04-experimentos-e-evolucao.md)
