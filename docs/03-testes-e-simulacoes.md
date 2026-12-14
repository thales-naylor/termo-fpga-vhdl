# 3. Testes e Simulações

> [← Anterior: Máquinas de Estado](02-maquinas-de-estado.md) | [Voltar ao README](../README.md) | [Próximo: Experimentos e Evolução →](04-experimentos-e-evolucao.md)

Testamos o projeto em três etapas: **módulos isolados no ModelSim**, **simulação integrada gravando frames VGA via `TEXTIO`** e **simulação interativa em tempo real** compilando o VHDL para C++ com GHDL e Verilator.

---

## 3.1. Testes Unitários no ModelSim

### 3.1.1. `Interface_Digitacao` — [`tb/tb_digitacao.vhd`](../tb/tb_digitacao.vhd)
Usamos sinais auxiliares (`to_char`) para ver as letras direto na forma de onda do ModelSim e testar:
1. `Enter` ignorado com palavra incompleta (`"PO___"`).
2. `Backspace`, preenchimento completo (`"PLACA"`), bloqueio da 6ª letra com o buffer cheio (`cursor = 5`) e limpeza com `ESC`.
3. Digitação fora de ordem (`"TERMO"`) com setas e salto automático do cursor (*Skipper*).
4. `Backspace` no meio da palavra, apagando a letra sem mover o cursor.

![Simulação de Interface_Digitacao no ModelSim](img/sim_digitacao.png)

### 3.1.2. `Analista_Termo` — Teste Completo (59.049 Combinações)
Para testar todos os casos de letras repetidas, geramos todos os **59.049 pares *(chute, alvo)*** possíveis de 5 letras no alfabeto `{A, B, C}` ($3^{10}$).

Os resultados esperados foram gerados por um *golden model* em Python feito pelo grupo (conferido contra outras implementações independentes) e comparados no ModelSim via `TEXTIO`. O módulo passou nos **59.049 casos com 0 falhas**:

![Resultado da validação exaustiva do Analista_Termo no ModelSim](img/sim_analista_59k.png)

### 3.1.3. `Gerador_Aleatorio` — [`tb/tb_gerador_aleatorio.vhd`](../tb/tb_gerador_aleatorio.vhd)
Testamos leituras alternadas de `gerar` (1 ciclo em alto, 1 em baixo) e 15 ciclos seguidos para conferir se os índices sorteados variavam sem padrões repetitivos.

![Forma de onda do Gerador_Aleatorio no ModelSim](img/sim_gerador_aleatorio.png)

### 3.1.4. `Interface_Teclado` — [`tb/tb_interface_teclado.vhd`](../tb/tb_interface_teclado.vhd)
Testamos a versão final em 50 MHz (registro na soltura `0xF0`) com protocolo PS/2 a 20 kHz (11 bits + paridade ímpar):
1. **Ruído curto:** pulsos de 800 ns (< 4 µs do debounce), todos filtrados.
2. **Tecla segurada (*Typematic Repeat*):** 3 *Make Codes* seguidos de `'A'` (`0x1C`) + `0xF0 0x1C`, gerando exatamente **1 pulso** de `tecla_valida`.
3. ***Rollover*:** `'M'` (`0x3A`) e `'O'` (`0x44`) pressionadas juntas, soltando `'O'` e depois `'M'` — ambas registradas sem travar.
4. **Teclas estendidas (`0xE0`):** setas esquerda (`0x6B`) e direita (`0x74`), ignorando o prefixo `0xE0`.
5. **Tecla não mapeada + ruído:** `Shift` (`0x12`) com ruído no meio, sem gerar pulso.
6. **`Enter` (`0x5A`)** e **mesma letra repetida (`'S'` duas vezes)**, gerando dois pulsos separados.
7. Na versão final, o testbench também inclui o campo `controles_out.stats` (`TAB` / `4`).

---

## 3.2. Testes Visuais (VGA) e Integração via `TEXTIO`

Os testbenches gravam os pixels ativos (`640 × 480`) em `.txt` (RGB hexadecimal de 24 bits por linha) via `STD.TEXTIO`.

### Visualizador `tb/display.html`
Para ver os frames do ModelSim no navegador, fizemos com IA uma versão modificada do [`fcayci/vhdl-display-simulator`](https://github.com/fcayci/vhdl-display-simulator) em [`tb/display.html`](../tb/display.html), que permite:
- Carregar vários `.txt` de uma vez na ordem certa (`frame_q0.txt` .. `frame_q9.txt`).
- Navegar frame por frame em `<canvas>` pixelado.
- Exportar um GIF animado direto dos frames carregados.

### Sprites e Paletas
Teste isolado do `Controlador_VGA` ([`tb/legado/demonstracao_tb.vhd`](../tb/legado/demonstracao_tb.vhd)) com os 27 sprites iniciais (vazio + `A`–`Z`) nas paletas de `DICIONARIO_PALETAS`, incluindo a borda de 2 pixels na `PALETA_CURSOR` (6ª linha):

![Teste de renderização do alfabeto A-Z nas paletas VGA](img/vga_paletas_alfabeto.png)

### Layout dos 3 Modos (Termo, Dueto e Quarteto)
Capturas feitas com [`tb/legado/tb_visual.vhd`](../tb/legado/tb_visual.vhd), conferindo o posicionamento dos tabuleiros, o *Palette Swapping* e o bloqueio de tabuleiros vencidos:

> **Obs.:** essas três imagens são da revisão `40 × 30` (que ainda tinha o título fixo no topo). Nas revisões otimizadas (`9 × 32` e `11 × 32` final), o título fixo saiu, mantendo a mesma geometria dos tabuleiros (ver [Seção 4.3](04-experimentos-e-evolucao.md#43-otimização-da-matriz-de-vídeo-no-map-do-ise-163--63)).

| Termo (1 tabuleiro) | Dueto (2 tabuleiros) | Quarteto (4 tabuleiros) |
| :---: | :---: | :---: |
| ![Simulação VGA - Modo Termo](img/vga_sim_termo.png) | ![Simulação VGA - Modo Dueto](img/vga_sim_dueto.png) | ![Simulação VGA - Modo Quarteto](img/vga_sim_quarteto.png) |

### Simulação Integrada do `Top_Level_Termo` — [`tb/tb_toplevel.vhd`](../tb/tb_toplevel.vhd)
Simulação de uma partida inteira de **Quarteto** enviando *scan codes* PS/2 direto no `Top_Level_Termo` (tecla `'3'` + 9 chutes de 5 letras + `Enter`), salvando `frame_q0.txt` até `frame_q9.txt` e montando o GIF no [`tb/display.html`](../tb/display.html):

![Simulação integrada do Top_Level_Termo no modo Quarteto (ModelSim + display.html)](img/simulacao_quarteto.gif)

---

## 3.3. Simulador Interativo em Tempo Real (Verilator + Craft Anything)

Como o ModelSim demora vários minutos por frame VGA, montamos um **simulador em tempo real** com o próprio VHDL do projeto (mantido fora do repositório por ter executáveis locais).

Ele foi feito com o **Craft Anything** (aplicativo de vibecoding) e IA compilando o VHDL em C++:
1. **GHDL:** sintetiza `Top_Level_Termo` para Verilog (`ghdl --synth --std=08 --out=verilog`).
2. **Verilator:** compila o Verilog para um executável C++ nativo (`VTop_Level_Termo`).
3. **Overrides só de simulação:** para rodar em bom FPS sem mexer nos arquivos originais, o build troca `Controlador_VGA` por uma varredura sem tempos de borda (`643 × 483` em 50 MHz) e `Interface_Teclado` por uma versão sem atraso de debounce.
4. **API HTTP local (`:8080`):** expõe o *framebuffer* VGA (`/api/frame`), injeção de teclas PS/2 (`/api/key`) e reset (`/api/pin`, `/api/control`), permitindo jogar Termo, Dueto e Quarteto em tempo real pelo teclado do PC.

Também recompilamos o simulador com a versão final (`estatisticas.vhd` + 1.024 palavras + sprites `0`–`9`/`:`) para testar a abertura automática das estatísticas, as barras contínuas, a `PALETA_TITULO` e o atalho `TAB`/`4` antes de gravar na placa.

### Vídeo no Simulador em Tempo Real

Demonstração dos três modos (Termo, Dueto e Quarteto), log PS/2 em tempo real, banco de 1.024 palavras e abertura automática da tela de estatísticas ao final de cada partida:

https://github.com/user-attachments/assets/78ad9b57-4435-4db7-9178-1b15ec2eff46

---

> [← Anterior: Máquinas de Estado](02-maquinas-de-estado.md) | [Voltar ao README](../README.md) | [Próximo: Experimentos e Evolução →](04-experimentos-e-evolucao.md)
