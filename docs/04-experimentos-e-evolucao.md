# 4. Experimentos em Sala e Evolução do Projeto

> [← Anterior: Testes e Simulações](03-testes-e-simulacoes.md) | [Voltar ao README](../README.md) | [Próximo: Uso de IA →](05-uso-de-ia.md)

Durante a integração dos módulos e os testes no **ISE** para a **Spartan-3AN**, surgiram problemas de VHDL-93, teclado PS/2 e área na FPGA. Abaixo estão as mudanças feitas até a versão final (1.024 palavras + estatísticas) e o resultado na placa.

---

## 4.1. Arrays Multidimensionais no VHDL-93 (`termo_pkg.vhd`)

Em uma versão anterior, o histórico de análises dos 4 tabuleiros era um **array aninhado de 3 dimensões** (`4 tabuleiros × 9 tentativas × 5 letras`, ou 4 dimensões contando o `std_logic_vector(1 downto 0)`). Funcionava em simulação (como ainda aparece no testbench antigo [`tb/legado/tb_visual.vhd`](../tb/legado/tb_visual.vhd)), mas não compilou no **VHDL-93** do ISE para a Spartan-3AN.

**Solução:** trocamos no [`termo_pkg.vhd`](../termo_pkg.vhd) para um vetor de 36 posições (`4 × 9`). No `Motor_Jogo` e no `Montador_Matriz`, só mudamos o acesso para `indice_tabuleiro * 9 + indice_tentativa`:

```vhdl
-- termo_pkg.vhd
type tipo_vetor_historico_analises is array (0 to 35) of tipo_analise_palavra;

-- motor_jogo.vhd
reg_hist_ana(j * 9 + linha_interna) <= res_analistas(j);

-- montador_matriz.vhd
cor_da_analise := hist_analises(indice_tabuleiro * 9 + indice_tentativa)(indice_letra);
```

---

## 4.2. Reescrita do Driver PS/2: *Make Code* → *Break Code* (`interface_teclado.vhd`)

A primeira versão da `Interface_Teclado` tinha três problemas:
1. **Mais de um domínio de clock:** usava `falling_edge(deb_ps2_clk)` como clock separado e `falling_edge(clk)` no timeout.
2. **Registro no *Make Code* com bloqueio:** registrava ao apertar e travava esperando `0xF0` + qualquer byte seguinte.
3. **Erro em *Key Rollover*:** apertar uma segunda tecla antes de soltar a primeira (`Make A → Make B → F0 A → F0 B`) perdia a segunda tecla e podia dessincronizar a FSM.

**Solução:** refizemos [`interface_teclado.vhd`](../interface_teclado.vhd):
- Tudo em **um único domínio de 50 MHz**, detectando a descida de `ps2_clk` de forma síncrona (`deb_ps2_clk_ant = '1' and deb_ps2_clk = '0'`).
- FSM de **2 estados** (`AGUARDA_F0` → `DECODIFICA_SOLTURA`) registrando apenas na soltura (`0xF0 + scan_code`), o que resolve tanto tecla segurada quanto *rollover*.
- Adicionamos a barra de espaço (`x"29"`) como `direita`, além de `TAB` (`x"0D"`) e `4` (`x"25"`) para alternar as estatísticas.

---

## 4.3. Otimização da Matriz de Vídeo no *Map* do ISE (163% → 63%)

Na primeira compilação no **ISE** para a Spartan-3AN (com 450 palavras e 27 sprites em `.coe` e [`Top_Level_Termo.ucf`](../Top_Level_Termo.ucf)):

1. **`Check Syntax`:** passou sem erros.
2. **`Synthesize - XST` e `Map` (matriz `40 × 30`):** reprovou no *Map* com **163%** de ocupação na Spartan-3AN. O problema era o `Montador_Matriz` guardar a tela inteira (`40 × 30 = 1.200` células de 8 bits = 9.600 FFs) e gerar toda a lógica de multiplexação para o `Controlador_VGA` ler qualquer célula.
3. **Ajuste feito na aula (`40 × 30` → `9 × 32`):** reduzimos a matriz para `tipo_grade_jogo` (`9 × 32 = 288` células, 76% menor):
   - O `Montador_Matriz` passou a guardar só a região dos tabuleiros, sem o título fixo no topo.
   - O `Controlador_VGA` passou a centralizar essa janela `9 × 32` e preencher o resto da tela com fundo bege.
4. **Novo `Map`:** caiu de **163% para 63%** (3.754 / 5.888 Slices), passando no *Map*.

---

## 4.4. Expansão para 1.024 Palavras e Módulo de Estatísticas (63% → ~87%)

Olhando o relatório de *Map* (`Top_Level_Termo_map.mrp`), vimos duas melhorias possíveis antes da versão final na placa:

1. **Banco de 1.024 palavras em 2 BRAMs (0 Slices extras):** a Spartan-3AN (`xc3s700an`) tem **20 BRAMs (`RAMB16BWE`)** e estávamos usando só 1 (5%). Como a lista antiga de 450 palavras era cortada em ordem alfabética (de `ABADE` até `MAMAE`), filtramos uma lista completa do português (sem acentos, `ç`, conjugações e palavras raras) para montar **1.024 palavras comuns de `A` a `Z`**, endereçadas em 10 bits (`BITS_ENDERECO = 10`) usando **2 BRAMs** e sem gastar Slices extras.
2. **Tela de estatísticas:** adicionamos [`estatisticas.vhd`](../estatisticas.vhd) (contadores `0..99`, total e moda por modo), expandimos a ROM de sprites para 64 posições em 1 BRAM (`1024 × 16`, com `0`–`9` e `:`), mudamos a grade para `11 × 32` células de 9 bits (`3.168` bits em registradores) e criamos a `PALETA_BARRA` no `Controlador_VGA` (só bordas superior e inferior, formando barras verdes contínuas).
3. **Ocupação final:** com as estatísticas e a grade `11 × 32 × 9` bits, o *Map* subiu de **63% para cerca de 87%**, ainda dentro do limite da placa.

| Revisão | Matriz | Bits/célula | Registradores | Palavras na ROM | *Map* (Spartan-3AN) |
| :--- | :---: | :---: | :---: | :---: | :--- |
| Inicial (`tipo_mapa_tela`) | `40 × 30` (1.200) | 8 bits | 9.600 bits | 450 | Reprovado (**163%** Slices) |
| Intermediária (sem estatísticas) | `9 × 32` (288) | 8 bits | 2.304 bits | 32 / 1.024 | Aprovado (**63%** Slices) |
| **Final (com estatísticas)** | **`11 × 32` (352)** | **9 bits** | **3.168 bits** | **1.024 (2 BRAMs)** | **Aprovado (~87% Slices)** |

---

## 4.5. Outros Ajustes

- **Espera pós-Enter (`digitacao.vhd`):** contador de 64 ciclos (`aguardando_limpeza`) antes de zerar `reg_palavra`, mantendo `chute_atual` estável até o `Motor_Jogo` e os `Analista_Termo` lerem o chute.
- **Latência de 1 ciclo da BRAM (`controlador_jogo.vhd`):** estados `BUSCA_1` a `SALVA_4` em *pipeline*, enviando o endereço em um ciclo e lendo `palavra_encontrada` no ciclo seguinte.

---

## 4.6. Validação na Placa Spartan-3AN

Fizemos a síntese completa, geração do *bitstream* e gravação na placa **Spartan-3AN** (`xc3s700an-4fgg484`). **Tanto a versão sem estatísticas (63%) quanto a versão final com estatísticas (~87%) e 1.024 palavras compilaram e funcionaram normalmente na placa**, com teclado PS/2 e monitor VGA reais.

### Checklist de Validação na Placa
- [x] Síntese com ROMs inferidas em BRAM: [`banco_palavras.vhd`](../banco_palavras.vhd) (1.024 palavras, 2 BRAMs) e [`rom_sprites.vhd`](../rom_sprites.vhd) (64 sprites com `0`–`9` e `:`, 1 BRAM).
- [x] `Synthesize - XST`, `Translate`, `Map` (63% sem estatísticas / ~87% com estatísticas), `Place & Route` e `Generate Programming File` com [`Top_Level_Termo.ucf`](../Top_Level_Termo.ucf).
- [x] Imagem VGA estável (640×480 @ 60 Hz), centralização dos tabuleiros, paletas e cursor.
- [x] Digitação no teclado PS/2 físico (`A`–`Z`, setas/Espaço, `Backspace`, `Enter`, `ESC`, `TAB`/`4` e *rollover*).
- [x] Partidas completas nos três modos (`1` Termo, `2` Dueto e `3` Quarteto), abertura automática das estatísticas ao fim das partidas e contadores mantidos entre rodadas.

### Vídeo na Placa (Spartan-3AN)

Placa Spartan-3AN rodando com monitor VGA e teclado PS/2 físicos (partida vencida no Quarteto e troca para Dueto e Termo):

https://github.com/user-attachments/assets/556bf080-cb80-42af-bb89-1828b7adc9fd

---

> [← Anterior: Testes e Simulações](03-testes-e-simulacoes.md) | [Voltar ao README](../README.md) | [Próximo: Uso de IA →](05-uso-de-ia.md)
