# 4. Experimentos em Sala e Evolução do Projeto

> [← Anterior: Testes e Simulações](03-testes-e-simulacoes.md) | [Voltar ao README](../README.md)

Ao longo da integração entre os módulos e das aulas de laboratório com o **Xilinx ISE** para a placa **Spartan-3AN**, surgiram problemas de compatibilidade do VHDL, protocolo do teclado e limite de área na FPGA. Esta seção resume as dificuldades encontradas, as alterações feitas e o andamento dos testes em laboratório.

---

## 4.1. Incompatibilidade de Arrays Multidimensionais no VHDL-93 (`termo_pkg.vhd`)

Em uma versão inicial do projeto, o histórico de análises dos 4 tabuleiros era declarado como um **array aninhado de 3 dimensões** (4 dimensões contando o `std_logic_vector(1 downto 0)` interno): `4 tabuleiros × 9 tentativas × 5 letras`. Embora aceito em simulação (como ainda pode ser visto no testbench legado [`tb/legado/tb_visual.vhd`](../tb/legado/tb_visual.vhd), que indexava `hist_analises_tb(tab)(tent)`), essa estrutura apresentou incompatibilidade com o padrão **VHDL-93** empregado pelo Xilinx ISE para a família Spartan-3AN.

**Solução adotada:** transformamos a matriz no [`termo_pkg.vhd`](../termo_pkg.vhd) em um vetor simples de 36 posições (`4 × 9`). Com isso, não foi preciso adicionar nenhuma linha extra de lógica no `Motor_Jogo` nem no `Montador_Matriz`, apenas trocar os dois índices pelo cálculo `indice_tabuleiro * 9 + indice_tentativa`:

```vhdl
-- Em termo_pkg.vhd (formato final compativel com VHDL-93)
type tipo_vetor_historico_analises is array (0 to 35) of tipo_analise_palavra;

-- Em motor_jogo.vhd (escrita do resultado do analista j na linha atual)
reg_hist_ana(j * 9 + linha_interna) <= res_analistas(j);

-- Em montador_matriz.vhd (leitura da cor analisada)
cor_da_analise := hist_analises(indice_tabuleiro * 9 + indice_tentativa)(indice_letra);
```

---

## 4.2. Reescrita do Driver PS/2: de *Make Code* para *Break Code* (`interface_teclado.vhd`)

A primeira versão da `Interface_Teclado` tinha três problemas principais:
1. **Múltiplos domínios de clock e borda de descida:** o receptor serial usava `falling_edge(deb_ps2_clk)` como clock de processo separado e o temporizador de pausa operava em `falling_edge(clk)`, exigindo sincronização manual (`pulso_pronto`) entre domínios.
2. **Registro no *Make Code* com bloqueio cego (`AGUARDA_SOLTURA` → `IGNORA_CODIGO`):** ao receber qualquer *Make Code*, a FSM registrava a tecla e travava todas as novas entradas até enxergar um `0xF0` seguido de qualquer byte.
3. **Falha em *Key Rollover*:** se o jogador pressionasse rapidamente uma segunda tecla antes de soltar a primeira (sequência `Make A → Make B → F0 A → F0 B`), a segunda tecla era perdida e a FSM podia dessincronizar ao descartar o byte errado.

**Solução adotada:** reescrita completa da [`interface_teclado.vhd`](../interface_teclado.vhd):
- Todo o módulo passou a operar em **domínio único de 50 MHz**, detectando a borda de descida do clock PS/2 de forma síncrona (`deb_ps2_clk_ant = '1' and deb_ps2_clk = '0'`).
- A FSM foi simplificada para apenas **2 estados** (`AGUARDA_F0` → `DECODIFICA_SOLTURA`), registrando a tecla exclusivamente na soltura (`0xF0 + scan_code`). Como cada tecla solta sempre envia seu próprio par `0xF0 + código`, tanto o *typematic repeat* quanto o *rollover* de teclas simultâneas ficam resolvidos naturalmente.
- Adicionou-se o mapeamento da barra de espaço (`x"29"`) como `direita`, facilitando avançar o cursor entre as lacunas durante a digitação.

---

## 4.3. Otimização da Matriz de Vídeo no *Mapping* do ISE (163% → 63%)

Na aula de laboratório do dia **04/12**, levamos a versão final já validada no ModelSim e no simulador em tempo real para compilar no **Xilinx ISE** na Spartan-3AN (com os arquivos `.coe` de 450 palavras e 27 sprites e o arquivo de pinagem [`Top_Level_Termo.ucf`](../Top_Level_Termo.ucf)).

Durante a compilação no ISE, aconteceu o seguinte:

1. **`Check Syntax`:** aprovado sem erros.
2. **`Synthesize - XST` e `Map` (versão com matriz `40 × 30`):** reprovado na etapa de *Mapping*, atingindo **163%** da capacidade lógica disponível na placa Spartan-3AN. O gargalo era o `Montador_Matriz` antigo, que mantinha em flip-flops a tela inteira (`40 × 30 = 1.200` células de 8 bits = 9.600 registradores) além de toda a lógica de multiplexação necessária para o `Controlador_VGA` ler qualquer posição dessa matriz.
3. **Alteração feita em laboratório (`40 × 30` → `9 × 32`):** trocamos na hora a matriz entre `Montador_Matriz` e `Controlador_VGA` pelo tipo `tipo_grade_jogo` (`9 × 32 = 288` células, redução de **76%** no tamanho da matriz de tela):
   - O `Montador_Matriz` passou a armazenar exclusivamente a região útil dos tabuleiros (9 linhas × 32 colunas), removendo o cabeçalho estático de título.
   - O `Controlador_VGA` passou a posicionar essa janela `9 × 32` no centro da tela (`lin_matriz` de `11` a `19`, `col_matriz` de `4` a `35`) e retornar diretamente o código constante `"10100000"` (fundo bege vazio) para toda a área externa.
4. **Novo `Map` após otimização:** o uso de recursos caiu de **163% para 63%**, sendo **aprovado no *Mapping*** dentro da capacidade da Spartan-3AN.

| Revisão do Vídeo | Dimensão da Matriz | Células (8 bits) | Bits em Registradores | Resultado no *Map* (Spartan-3AN) |
| :--- | :---: | :---: | :---: | :--- |
| Anterior (`tipo_mapa_tela`) | `40 × 30` | 1.200 | 9.600 bits | Reprovado (**163%** de ocupação) |
| Atual (`tipo_grade_jogo`) | `9 × 32` | 288 | 2.304 bits | Aprovado (**63%** de ocupação) |

---

## 4.4. Outros Ajustes de Integração

- **Estabilidade do chute pós-Enter (`digitacao.vhd`):** adicionado um contador de espera de 64 ciclos (`aguardando_limpeza`) antes de limpar `reg_palavra`, garantindo que `chute_atual` permaneça intacto até o `Motor_Jogo` e os `Analista_Termo` registrarem o chute.
- **Latência de 1 ciclo da BRAM (`controlador_jogo.vhd`):** estados `BUSCA_1` a `SALVA_4` implementam leitura em *pipeline*, enviando um endereço em um ciclo de clock e lendo `palavra_encontrada` no ciclo seguinte.

---

## 4.5. Validação Prática na Placa Spartan-3AN

Depois de passar na etapa de *Mapping* com **63%** de ocupação na aula de **04/12**, o tempo de laboratório acabou antes de conseguirmos gravar o projeto na placa. A geração final do *bitstream* e o teste físico na Spartan-3AN com monitor VGA e teclado PS/2 ficaram para a próxima aula (**11/12**):

### Checklist de Validação em Bancada (Spartan-3AN)
- [ ] Síntese com IP Cores BRAM gerados a partir de [`banco_palavras.coe`](../banco_palavras.coe) (450 palavras) e [`sprites.coe`](../sprites.coe) (27 sprites).
- [ ] `Translate`, `Map` (~63%), `Place & Route` e `Generate Programming File` com [`Top_Level_Termo.ucf`](../Top_Level_Termo.ucf).
- [ ] Verificação de imagem VGA estável (640×480 @ 60 Hz), centralização da grade `9 × 32`, cores das paletas e bordas do cursor.
- [ ] Teste de digitação no teclado PS/2 físico (letras `A`–`Z`, setas/Espaço, `Backspace`, `Enter`, `ESC` e *rollover*).
- [ ] Teste completo de partida nos três modos (`1` Termo, `2` Dueto e `3` Quarteto).

> **Observações do teste em placa:**
> *(A ser preenchido após o teste prático na Spartan-3AN.)*

---

> [← Anterior: Testes e Simulações](03-testes-e-simulacoes.md) | [Voltar ao README](../README.md)
