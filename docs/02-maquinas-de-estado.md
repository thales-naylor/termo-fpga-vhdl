# 2. Máquinas de Estado (FSMs)

> [← Anterior: Arquitetura e Módulos](01-arquitetura-e-modulos.md) | [Voltar ao README](../README.md) | [Próximo: Testes e Simulações →](03-testes-e-simulacoes.md)

O projeto tem **seis máquinas de estado**, todas síncronas em 50 MHz.

---

## 2.1. `Interface_Teclado` ([`interface_teclado.vhd`](../interface_teclado.vhd))

Registra a tecla na soltura (*Break Code*, `0xF0`), evitando repetição ao segurar a tecla (*typematic repeat*) e problemas de *rollover*.

```mermaid
stateDiagram-v2
    [*] --> AGUARDA_F0 : reset = '1'
    AGUARDA_F0 --> DECODIFICA_SOLTURA : byte_pronto = '1' e scan_code = 0xF0
    AGUARDA_F0 --> AGUARDA_F0 : outro byte (Make Code ou 0xE0)
    DECODIFICA_SOLTURA --> AGUARDA_F0 : byte_pronto = '1'<br/>(decodifica e emite tecla_valida se valida)
```

| Estado | O que faz | Saída |
| :--- | :--- | :--- |
| `AGUARDA_F0` | Ignora *Make Codes*, repetições e prefixos `0xE0`. Só avança quando chega `x"F0"`. | `tecla_valida <= '0'` |
| `DECODIFICA_SOLTURA` | Decodifica o byte seguinte na tabela PS/2 Set 2 (`A`–`Z`, `Enter`, `Backspace`, `ESC`, `1`–`3`, Setas/Espaço e `TAB`/`4`). Se for válida, atualiza `letra_out`/`controles_out`, pulsa `tecla_valida = '1'` por 1 ciclo e volta para `AGUARDA_F0`. | `tecla_valida <= '1'` (se válida) |

```vhdl
case estado_atual is
    when AGUARDA_F0 =>
        if byte_pronto = '1' and scan_code = x"F0" then
            estado_atual <= DECODIFICA_SOLTURA;
        end if;

    when DECODIFICA_SOLTURA =>
        if byte_pronto = '1' then
            -- Mapeia scan_code (A-Z, controles de jogo e TAB/'4' em controles.stats)
            if eh_valida = '1' then
                letra_out     <= temp_letra;
                controles_out <= temp_controles;
                tecla_valida  <= '1';
            end if;
            estado_atual <= AGUARDA_F0;
        end if;
end case;
```

---

## 2.2. `Interface_Digitacao` ([`digitacao.vhd`](../digitacao.vhd))

O estado é o próprio sinal `estado_cursor` (`0..4` para as 5 lacunas e `5` para palavra cheia), junto com a espera de limpeza (`aguardando_limpeza`) depois do `Enter`.

```mermaid
stateDiagram-v2
    [*] --> POS_0 : rst = '1' ou ESC
    POS_0 : Cursor = 0 (Lacuna 0)
    POS_1 : Cursor = 1 (Lacuna 1)
    POS_2 : Cursor = 2 (Lacuna 2)
    POS_3 : Cursor = 3 (Lacuna 3)
    POS_4 : Cursor = 4 (Lacuna 4)
    POS_5 : Cursor = 5 (Buffer Cheio)
    LIMP : Aguardando Limpeza (64 ciclos)

    POS_0 --> POS_1 : Direita ou Letra (Skipper)
    POS_1 --> POS_2 : Direita ou Letra (Skipper)
    POS_2 --> POS_3 : Direita ou Letra (Skipper)
    POS_3 --> POS_4 : Direita ou Letra (Skipper)
    POS_4 --> POS_5 : Letra (ultima lacuna)

    POS_5 --> POS_4 : Esquerda ou Backspace (apaga pos 4)
    POS_4 --> POS_3 : Esquerda ou Backspace (se vazia)
    POS_3 --> POS_2 : Esquerda ou Backspace (se vazia)
    POS_2 --> POS_1 : Esquerda ou Backspace (se vazia)
    POS_1 --> POS_0 : Esquerda ou Backspace (se vazia)

    POS_5 --> LIMP : Enter (5 letras preenchidas)<br/>confirmar_chute = '1'
    POS_0 --> LIMP : Enter (se todas 5 preenchidas)
    LIMP --> POS_0 : cont_limpeza = 63<br/>(limpa reg_palavra)
```

> ***Skipper*:** ao digitar em qualquer posição `0..3`, o cursor pula direto para a próxima lacuna vazia à direita (ou para `5` se não houver nenhuma vazia).

```vhdl
if aguardando_limpeza = '1' then
    if cont_limpeza = 63 then
        reg_palavra        <= (others => LETRA_VAZIA);
        estado_cursor      <= 0;
        aguardando_limpeza <= '0';
        cont_limpeza       <= 0;
    else
        cont_limpeza <= cont_limpeza + 1;
    end if;
elsif tecla_valida = '1' then
    -- ESC, Esquerda, Direita, Backspace, Enter (valida 5 letras) e Insercao + Skipper
```

---

## 2.3. `Controlador_Geral_Jogo` ([`controlador_jogo.vhd`](../controlador_jogo.vhd))

FSM de **11 estados**: reinicialização, sorteio de 4 endereços únicos (10 bits), *pipeline* de leitura na BRAM e partida ativa.

```mermaid
stateDiagram-v2
    [*] --> REINICIA : rst_fisico = '1'
    REINICIA --> SORTEIA_1 : rst_subsistemas='1'<br/>gatilho_rng='1'
    SORTEIA_1 --> SORTEIA_2 : rng <= 1023 (salva end_1)
    SORTEIA_2 --> SORTEIA_3 : rng <= 1023 e != end_1 (salva end_2)
    SORTEIA_3 --> SORTEIA_4 : rng <= 1023 e unico (salva end_3)
    SORTEIA_4 --> BUSCA_1 : rng <= 1023 e unico (salva end_4)<br/>gatilho_rng='0', addr=end_1
    BUSCA_1 --> BUSCA_2 : addr = end_2
    BUSCA_2 --> BUSCA_3 : alvo(0) <= rom, addr = end_3
    BUSCA_3 --> BUSCA_4 : alvo(1) <= rom, addr = end_4
    BUSCA_4 --> SALVA_4 : alvo(2) <= rom
    SALVA_4 --> JOGANDO : alvo(3) <= rom<br/>rst_subsistemas = '0'
    JOGANDO --> REINICIA : tecla_valida='1' e<br/>(ESC ou Modo 1/2/3)
```

| Estados | O que fazem |
| :--- | :--- |
| `REINICIA` | Mantém `Motor_Jogo` e `Interface_Digitacao` em reset (`rst_subsistemas = '1'`, sem zerar `estatisticas`) e liga `gatilho_rng`. |
| `SORTEIA_1` .. `SORTEIA_4` | Pega 4 endereços distintos de 10 bits do LFSR (`<= 1023`), sem repetir palavras entre tabuleiros. |
| `BUSCA_1` .. `SALVA_4` | Manda um endereço por ciclo na BRAM e salva a palavra no ciclo seguinte (1 ciclo de latência), carregando os 4 alvos em 5 ciclos. |
| `JOGANDO` | Solta `rst_subsistemas <= '0'` e `tecla_valida_filtrada`, observando `ESC` e `1`/`2`/`3` para reiniciar ou trocar de modo. |

---

## 2.4. `Motor_Jogo` ([`motor_jogo.vhd`](../motor_jogo.vhd))

Controla cada rodada, o *handshake* (`iniciar` / `pronto`) com os 4 `Analista_Termo` e o fim da partida.

```mermaid
stateDiagram-v2
    [*] --> AGUARDA_CHUTE : reset = '1'
    AGUARDA_CHUTE --> ESPERA_ANALISTAS : confirmar_chute = '1' e<br/>linha < limite_tentativas
    ESPERA_ANALISTAS --> AVALIA_TURNO : iniciar_analistas = pronto_analistas<br/>(grava hist_analises e reg_vitorias)
    AVALIA_TURNO --> FIM_JOGO : reg_vitorias = mascara_vitoria (venceu)<br/>ou linha = limite - 1 (perdeu)
    AVALIA_TURNO --> AGUARDA_CHUTE : partida continua<br/>(linha <= linha + 1)
    FIM_JOGO --> FIM_JOGO : aguarda reset (ESC / modo)
```

| Estado | O que faz |
| :--- | :--- |
| `AGUARDA_CHUTE` | Ao receber `confirmar_chute` dentro do limite de tentativas, salva o chute em `reg_hist_pal(linha_interna)` e ativa `iniciar_analistas(j)` só para os tabuleiros ativos ainda não vencidos. |
| `ESPERA_ANALISTAS` | Espera `iniciar_analistas = pronto_analistas`, grava cada resultado em `reg_hist_ana(j * 9 + linha_interna)`, marca `reg_vitorias(j)` se for `ANALISE_VITORIA` e zera `iniciar_analistas`. |
| `AVALIA_TURNO` | Soma 1 em `linha_interna`. Se `reg_vitorias = mascara_vitoria`, ativa `jogo_vencido` e vai para `FIM_JOGO`; se chegou na última tentativa, ativa `jogo_perdido` e vai para `FIM_JOGO` (o que dispara o registro em `estatisticas` e abre o popup no topo). Senão volta para `AGUARDA_CHUTE`. |
| `FIM_JOGO` | Trava novas jogadas até receber reset (`ESC`, modo ou `rst_btn`). |

---

## 2.5. `Analista_Termo` ([`analista.vhd`](../analista.vhd))

Compara chute e palavra-alvo em duas passadas (7 ciclos no total entre `iniciar` e `pronto`):

```mermaid
stateDiagram-v2
    [*] --> ESPERA : rst = '1'
    ESPERA --> AVALIA_VERDES : iniciar = '1'<br/>(congela chute/alvo, zera flags)
    AVALIA_VERDES --> AVALIA_AMARELOS : 1 ciclo (avalia 5 posicoes em paralelo)
    AVALIA_AMARELOS --> AVALIA_AMARELOS : idx_amarelo < 4<br/>(idx <= idx + 1)
    AVALIA_AMARELOS --> FIM : idx_amarelo = 4
    FIM --> ESPERA : iniciar = '0'<br/>(handshake concluido)
```

1. **`ESPERA`:** com `iniciar = '1'`, congela `chute` e `alvo`, limpa `alvo_usado` e zera `reg_cores` para `ANALISE_FALTANTE`.
2. **`AVALIA_VERDES` (1 ciclo):** testa as 5 posições em paralelo; onde bate, marca `ANALISE_CORRETA` e `alvo_usado(i) <= '1'`.
3. **`AVALIA_AMARELOS` (5 ciclos):** avalia uma posição `idx_amarelo` por ciclo; se não for verde, procura a letra no alvo em uma posição com `alvo_usado(j) = '0'`, marca `ANALISE_DESLOCADA`, seta `alvo_usado(j) <= '1'` e dá `exit`.
4. **`FIM`:** envia `cores_out`, sobe `pronto <= '1'` e espera `iniciar = '0'` para voltar a `ESPERA`.

```vhdl
when AVALIA_AMARELOS =>
    if reg_cores(idx_amarelo) = ANALISE_FALTANTE then
        for j in 0 to 4 loop
            if (reg_chute(idx_amarelo) = reg_alvo(j)) and (alvo_usado(j) = '0') then
                reg_cores(idx_amarelo) <= ANALISE_DESLOCADA;
                alvo_usado(j)          <= '1';
                exit;
            end if;
        end loop;
    end if;

    if idx_amarelo = 4 then
        estado_atual <= FIM;
    else
        idx_amarelo <= idx_amarelo + 1;
    end if;
```

---

## 2.6. `Montador_Matriz` ([`montador_matriz.vhd`](../montador_matriz.vhd))

Varre continuamente `memoria_tela` (`11 × 32` células de 9 bits = 352 posições) em ~**7 µs** a 50 MHz.

```mermaid
stateDiagram-v2
    [*] --> INICIO_VARREDURA : rst = '1'
    INICIO_VARREDURA --> PROCESSA_CELULA : linha=0, coluna=0
    PROCESSA_CELULA --> PROCESSA_CELULA : calcula tabuleiro + overlay stats<br/>grava memoria_tela(l, c)<br/>avanca coluna (0..31) e linha (0..10)
    PROCESSA_CELULA --> FIM_VARREDURA : coluna = 31 e linha = 10
    FIM_VARREDURA --> INICIO_VARREDURA : reinicia ciclo
```

Em `PROCESSA_CELULA`, cada posição `(varredura_linha, varredura_coluna)` passa por duas etapas:
1. **Tabuleiros (linhas `1..9`, `indice_tentativa = varredura_linha - 1`):**
   - **Tentativa anterior (`< linha_atual`):** lê `hist_analises(indice_tabuleiro * 9 + indice_tentativa)(indice_letra)`. Se for `ANALISE_NULA`, desenha bloqueado; senão monta `'0' & cor_da_analise & '0' & hist_palavras(...)`.
   - **Linha atual (`= linha_atual`):** se o tabuleiro já venceu (`vitorias_in`), bloqueia a linha; senão mostra `palavra_dig` com `PALETA_CURSOR` ou `PALETA_DIGITANDO`.
   - **Tentativas futuras (`> linha_atual`):** `PALETA_BLOQUEADO & SPRITE_VAZIO`.
2. **Popup de estatísticas (`mostrar_stats = '1'`, colunas `8..23`):**
   - Sobrepõe a área central com `PALETA_TITULO` (fundo bege liso + texto branco), desenhando cabeçalho (`TERMO`/`DUETO`/`QUARTETO` + `T:XX`), rótulos (`1:`..`N:` e `X:`), barras contínuas (`PALETA_BARRA`, calculadas por `calc_barra`) e contagens de 2 dígitos (`split_dec`).

---

> [← Anterior: Arquitetura e Módulos](01-arquitetura-e-modulos.md) | [Voltar ao README](../README.md) | [Próximo: Testes e Simulações →](03-testes-e-simulacoes.md)
