# 4. Experimentos em Sala e Evolução do Projeto

> [← Anterior: Testes e Simulações](03-testes-e-simulacoes.md) | [Voltar ao README](../README.md)

Ao longo da integração entre os módulos e das sessões de laboratório com o **Xilinx ISE** visando a placa **Spartan-3AN**, surgiram restrições importantes de síntese, compatibilidade de dialeto VHDL e protocolo físico. Esta seção documenta os principais problemas encontrados, as soluções aplicadas e o estado atual dos experimentos em bancada.

---

## 4.1. Incompatibilidade de Arrays Multidimensionais no VHDL-93 (`termo_pkg.vhd`)

Em uma versão inicial do projeto, o histórico de análises dos 4 tabuleiros era declarado como um **array aninhado de 3 dimensões** (4 dimensões contando o `std_logic_vector(1 downto 0)` interno): `4 tabuleiros × 9 tentativas × 5 letras`. Embora aceito em simulação (como ainda pode ser visto no testbench legado [`tb/legado/tb_visual.vhd`](../tb/legado/tb_visual.vhd), que indexava `hist_analises_tb(tab)(tent)`), essa estrutura apresentou incompatibilidade com o padrão **VHDL-93** empregado pelo Xilinx ISE para a família Spartan-3AN.

**Solução adotada:** achatamento da estrutura no [`termo_pkg.vhd`](../termo_pkg.vhd) para um vetor linear de 36 elementos (`4 × 9`), mantendo o mesmo significado sem adicionar nenhuma linha extra de lógica no `Motor_Jogo` ou no `Montador_Matriz` — apenas substituindo a indexação dupla pela aritmética de índice `indice_tabuleiro * 9 + indice_tentativa`:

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

A primeira versão da `Interface_Teclado` apresentava três fragilidades estruturais:
1. **Múltiplos domínios de clock e borda de descida:** o receptor serial usava `falling_edge(deb_ps2_clk)` como clock de processo separado e o temporizador de pausa operava em `falling_edge(clk)`, exigindo sincronização manual (`pulso_pronto`) entre domínios.
2. **Registro no *Make Code* com bloqueio cego (`AGUARDA_SOLTURA` → `IGNORA_CODIGO`):** ao receber qualquer *Make Code*, a FSM registrava a tecla e travava todas as novas entradas até enxergar um `0xF0` seguido de qualquer byte.
3. **Falha em *Key Rollover*:** se o jogador pressionasse rapidamente uma segunda tecla antes de soltar a primeira (sequência `Make A → Make B → F0 A → F0 B`), a segunda tecla era perdida e a FSM podia dessincronizar ao descartar o byte errado.

**Solução adotada:** reescrita completa da [`interface_teclado.vhd`](../interface_teclado.vhd):
- Todo o módulo passou a operar em **domínio único de 50 MHz**, detectando a borda de descida do clock PS/2 de forma síncrona (`deb_ps2_clk_ant = '1' and deb_ps2_clk = '0'`).
- A FSM foi simplificada para apenas **2 estados** (`AGUARDA_F0` → `DECODIFICA_SOLTURA`), registrando a tecla exclusivamente na soltura (`0xF0 + scan_code`). Como cada tecla solta sempre envia seu próprio par `0xF0 + código`, tanto o *typematic repeat* quanto o *rollover* de teclas simultâneas ficam resolvidos naturalmente.
- Adicionou-se o mapeamento da barra de espaço (`x"29"`) como `direita`, oferecendo um atalho mais ergonômico para avançar entre lacunas.

---

## 4.3. Otimização da Matriz de Vídeo no *Mapping* do ISE (163% → 63%)

Na sessão de laboratório do dia **04/12**, levamos a versão completa do projeto — já validada integralmente tanto no ModelSim (testes unitários e integrados) quanto no simulador interativo — para síntese no **Xilinx ISE** visando a Spartan-3AN (com os arquivos `.coe` de 450 palavras e 27 sprites e o arquivo de pinagem [`Top_Level_Termo.ucf`](../Top_Level_Termo.ucf)).

O fluxo de compilação apresentou o seguinte comportamento:

1. **`Check Syntax`:** aprovado sem erros.
2. **`Synthesize - XST` e `Map` (versão com matriz `40 × 30`):** reprovado na etapa de *Mapping*, atingindo **163%** da capacidade lógica disponível na placa Spartan-3AN. O gargalo era o `Montador_Matriz` antigo, que mantinha em flip-flops a tela inteira (`40 × 30 = 1.200` células de 8 bits = 9.600 registradores) somados à grande árvore de multiplexadores necessária para o `Controlador_VGA` ler qualquer célula da matriz combinacionalmente.
3. **Refatoração em laboratório (`40 × 30` → `9 × 32`):** alteramos na hora o barramento entre `Montador_Matriz` e `Controlador_VGA` para o tipo `tipo_grade_jogo` (`9 × 32 = 288` células — redução de **76%** no tamanho da matriz de tela):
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
- **Latência de 1 ciclo da BRAM (`controlador_jogo.vhd`):** estados `BUSCA_1` a `SALVA_4` implementam leitura em *pipeline*, alinhando o endereço requisitado no ciclo $t$ com a captura de `palavra_encontrada` no ciclo $t+1$.

---

## 4.5. Validação Prática na Placa Spartan-3AN

Após a aprovação na etapa de *Mapping* com **63%** de ocupação na aula de **04/12**, o tempo de laboratório encerrou antes da gravação do *bitstream* na placa física. A geração final do *bitstream* e o teste prático em bancada com monitor VGA e teclado PS/2 ficam preparados para a sessão seguinte (**11/12**):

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
