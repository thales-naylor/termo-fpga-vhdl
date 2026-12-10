# 2. Máquinas de Estado Construídas (FSMs)

> [← Anterior: Arquitetura e Módulos](01-arquitetura-e-modulos.md) | [Voltar ao README](../README.md) | [Próximo: Testes e Simulações →](03-testes-e-simulacoes.md)

O sistema é coordenado por **seis máquinas de estado síncronas** (todas operadas em 50 MHz), responsáveis desde a decodificação do protocolo PS/2 até a varredura contínua da grade de vídeo.

---

## 2.1. FSM do Driver de Teclado — `Interface_Teclado` ([`interface_teclado.vhd`](../interface_teclado.vhd))

Diferente de abordagens baseadas em *Make Code*, a FSM final opera **exclusivamente na soltura da tecla (*Break Code*)**. Isso elimina automaticamente o *typematic repeat* (repetição ao segurar uma tecla) e resolve problemas de *key rollover* (quando o usuário pressiona uma segunda tecla antes de soltar a primeira).

```mermaid
stateDiagram-v2
    [*] --> AGUARDA_F0 : reset = '1'
    AGUARDA_F0 --> DECODIFICA_SOLTURA : byte_pronto = '1' e scan_code = 0xF0
    AGUARDA_F0 --> AGUARDA_F0 : outro byte (Make Code ou 0xE0)
    DECODIFICA_SOLTURA --> AGUARDA_F0 : byte_pronto = '1'<br/>(decodifica e emite tecla_valida se valida)
```

| Estado | Comportamento | Saídas |
| :--- | :--- | :--- |
| `AGUARDA_F0` | Ignora todos os *Make Codes*, repetições e prefixos estendidos `0xE0`. Só avança quando `byte_pronto = '1'` e `scan_code = x"F0"`. | `tecla_valida <= '0'` |
| `DECODIFICA_SOLTURA` | Ao chegar o próximo byte (`byte_pronto = '1'`), consulta a tabela PS/2 Set 2. Se a tecla pertencer ao jogo (A–Z, Enter, Backspace, ESC, Modos 1–3, Setas ou Espaço), atualiza `letra_out`/`controles_out` e pulsa `tecla_valida = '1'` por 1 ciclo, retornando a `AGUARDA_F0`. | `tecla_valida <= '1'` (se `eh_valida = '1'`) |

```vhdl
-- Trecho de interface_teclado.vhd: FSM de decodificacao na soltura
case estado_atual is
    when AGUARDA_F0 =>
        if byte_pronto = '1' and scan_code = x"F0" then
            estado_atual <= DECODIFICA_SOLTURA;
        end if;

    when DECODIFICA_SOLTURA =>
        if byte_pronto = '1' then
            -- Mapeia scan_code (A-Z, Enter, Backspace, ESC, Modos 1-3, Setas e Espaco)
            if eh_valida = '1' then
                letra_out     <= temp_letra;
                controles_out <= temp_controles;
                tecla_valida  <= '1'; -- Pulso de 1 ciclo @ 50 MHz
            end if;
            estado_atual <= AGUARDA_F0;
        end if;
end case;
```

---

## 2.2. FSM Posicional de Digitação — `Interface_Digitacao` ([`digitacao.vhd`](../digitacao.vhd))

O módulo controla a formação da palavra de 5 letras através de uma **FSM posicional** mapeada diretamente no sinal `estado_cursor` (`0` a `4` = lacunas ativas; `5` = transbordo/buffer cheio), combinada com uma flag de temporização (`aguardando_limpeza`) após o envio do chute.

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

> **Observação sobre o algoritmo *Skipper*:** ao inserir uma letra em qualquer lacuna `0..3`, a lógica testa sequencialmente as lacunas seguintes e salta direto para a primeira vazia — ou para `5` caso todas as posições seguintes já estejam preenchidas (por exemplo, ao completar uma letra no meio da palavra usando as setas).

```vhdl
-- Trecho de digitacao.vhd: limpeza temporizada de 64 ciclos apos o Enter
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
    -- Trata ESC, Esquerda, Direita, Backspace, Enter (valida 5 letras) e Insercao + Skipper
```

---

## 2.3. FSM do Maestro — `Controlador_Geral_Jogo` ([`controlador_jogo.vhd`](../controlador_jogo.vhd))

Possui **11 estados** divididos em quatro fases: reinicialização, sorteio de 4 índices únicos, *pipeline* de leitura da BRAM e operação normal da partida.

```mermaid
stateDiagram-v2
    [*] --> REINICIA : rst_fisico = '1'
    REINICIA --> SORTEIA_1 : rst_subsistemas='1'<br/>gatilho_rng='1'
    SORTEIA_1 --> SORTEIA_2 : rng <= 449 (salva end_1)
    SORTEIA_2 --> SORTEIA_3 : rng <= 449 e != end_1 (salva end_2)
    SORTEIA_3 --> SORTEIA_4 : rng <= 449 e unico (salva end_3)
    SORTEIA_4 --> BUSCA_1 : rng <= 449 e unico (salva end_4)<br/>gatilho_rng='0', addr=end_1
    BUSCA_1 --> BUSCA_2 : addr = end_2
    BUSCA_2 --> BUSCA_3 : alvo(0) <= rom, addr = end_3
    BUSCA_3 --> BUSCA_4 : alvo(1) <= rom, addr = end_4
    BUSCA_4 --> SALVA_4 : alvo(2) <= rom
    SALVA_4 --> JOGANDO : alvo(3) <= rom<br/>rst_subsistemas = '0'
    JOGANDO --> REINICIA : tecla_valida='1' e<br/>(ESC ou Modo 1/2/3)
```

| Grupo de Estados | Função | Detalhe de Hardware |
| :--- | :--- | :--- |
| `REINICIA` | Mantém `Motor_Jogo` e `Interface_Digitacao` em reset (`rst_subsistemas = '1'`) e habilita o sorteio (`gatilho_rng = '1'`). | Bloqueia entradas do jogador durante a preparação. |
| `SORTEIA_1` .. `SORTEIA_4` | Captura 4 endereços distintos do LFSR garantindo `to_integer(unsigned(s_numero_rng)) <= 449`. | Descarta automaticamente índices `450..511` e repetições entre os 4 tabuleiros. |
| `BUSCA_1` .. `SALVA_4` | Injeta um endereço por ciclo na BRAM e coleta a palavra retornada no ciclo seguinte (latência de 1 clock). | Preenche `alvos_sorteados(0..3)` em apenas 5 ciclos de clock (100 ns). |
| `JOGANDO` | Libera `rst_subsistemas <= '0'` e `tecla_valida_filtrada`. Monitora `ESC` e teclas `1`/`2`/`3` para reiniciar ou trocar o modo. | Sempre sorteia 4 palavras distintas, mesmo nos modos 1 e 2. |

---

## 2.4. FSM do Motor de Turnos — `Motor_Jogo` ([`motor_jogo.vhd`](../motor_jogo.vhd))

Gerencia o ciclo de cada tentativa, coordenando o *handshake* (`iniciar` / `pronto`) com até 4 instâncias paralelas de `Analista_Termo` e avaliando as condições de vitória e derrota.

```mermaid
stateDiagram-v2
    [*] --> AGUARDA_CHUTE : reset = '1'
    AGUARDA_CHUTE --> ESPERA_ANALISTAS : confirmar_chute = '1' e<br/>linha < limite_tentativas
    ESPERA_ANALISTAS --> AVALIA_TURNO : iniciar_analistas = pronto_analistas<br/>(grava hist_analises e reg_vitorias)
    AVALIA_TURNO --> FIM_JOGO : reg_vitorias = mascara_vitoria (venceu)<br/>ou linha = limite - 1 (perdeu)
    AVALIA_TURNO --> AGUARDA_CHUTE : partida continua<br/>(linha <= linha + 1)
    FIM_JOGO --> FIM_JOGO : aguarda reset (ESC / modo)
```

| Estado | Ações Executadas |
| :--- | :--- |
| `AGUARDA_CHUTE` | Ao receber `confirmar_chute = '1'` (e havendo tentativas disponíveis), registra `chute_atual` em `reg_hist_pal(linha_interna)` e ativa `iniciar_analistas(j) <= '1'` apenas para os tabuleiros ativos que ainda não foram vencidos (`j < num_tabuleiros and reg_vitorias(j) = '0'`). |
| `ESPERA_ANALISTAS` | Aguarda `iniciar_analistas = pronto_analistas`. Quando todos os analistas disparados concluem, grava cada resultado em `reg_hist_ana(j * 9 + linha_interna)`, marca `reg_vitorias(j) <= '1'` se `res_analistas(j) = ANALISE_VITORIA` e baixa `iniciar_analistas <= "0000"`. |
| `AVALIA_TURNO` | Incrementa `linha_interna`. Se `reg_vitorias = mascara_vitoria`, ativa `jogo_vencido <= '1'` e vai para `FIM_JOGO`. Caso contrário, se `linha_interna = limite_tentativas - 1`, ativa `jogo_perdido <= '1'` e vai para `FIM_JOGO`. Senão, retorna a `AGUARDA_CHUTE`. |
| `FIM_JOGO` | Trava novas jogadas até o Maestro acionar `reset` (via `ESC`, mudança de modo ou botão físico). |

---

## 2.5. FSM do Verificador Lógico — `Analista_Termo` ([`analista.vhd`](../analista.vhd))

Executa a regra oficial de comparação de letras com tratamento exato de repetições em **duas passadas** (7 ciclos de clock no total entre disparo e sinalização de `pronto`):

```mermaid
stateDiagram-v2
    [*] --> ESPERA : rst = '1'
    ESPERA --> AVALIA_VERDES : iniciar = '1'<br/>(congela chute/alvo, zera flags)
    AVALIA_VERDES --> AVALIA_AMARELOS : 1 ciclo (avalia 5 posicoes em paralelo)
    AVALIA_AMARELOS --> AVALIA_AMARELOS : idx_amarelo < 4<br/>(idx <= idx + 1)
    AVALIA_AMARELOS --> FIM : idx_amarelo = 4
    FIM --> ESPERA : iniciar = '0'<br/>(handshake concluido)
```

1. **`ESPERA`:** mantém `pronto = '0'` e `idx_amarelo = 0`. Quando `iniciar = '1'`, registra `reg_chute <= chute`, `reg_alvo <= alvo`, limpa `alvo_usado` e inicializa `reg_cores` com `ANALISE_FALTANTE`.
2. **`AVALIA_VERDES` (1 ciclo):** percorre `i` de `0` a `4` em paralelo; se `reg_chute(i) = reg_alvo(i)`, marca `reg_cores(i) <= ANALISE_CORRETA` e consome a letra no alvo (`alvo_usado(i) <= '1'`).
3. **`AVALIA_AMARELOS` (5 ciclos):** a cada ciclo avalia uma posição `idx_amarelo` (`0..4`) do chute. Se ela não for verde (`reg_cores(idx_amarelo) = ANALISE_FALTANTE`), varre `j` de `0` a `4` no alvo buscando a primeira letra igual com `alvo_usado(j) = '0'`; encontrando, marca `ANALISE_DESLOCADA`, seta `alvo_usado(j) <= '1'` e interrompe o laço (`exit`).
4. **`FIM`:** expõe `cores_out <= reg_cores`, levanta `pronto <= '1'` e aguarda `iniciar = '0'` do `Motor_Jogo` antes de voltar a `ESPERA`.

```vhdl
-- Trecho de analista.vhd: fase sequencial de amarelos evitando contagem duplicada
when AVALIA_AMARELOS =>
    if reg_cores(idx_amarelo) = ANALISE_FALTANTE then
        for j in 0 to 4 loop
            if (reg_chute(idx_amarelo) = reg_alvo(j)) and (alvo_usado(j) = '0') then
                reg_cores(idx_amarelo) <= ANALISE_DESLOCADA;
                alvo_usado(j)          <= '1'; -- Consome a letra no alvo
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

## 2.6. FSM de Varredura da Grade de Vídeo — `Montador_Matriz` ([`montador_matriz.vhd`](../montador_matriz.vhd))

Atualiza continuamente a memória `memoria_tela` (`9 × 32` células = 288 posições) em aproximadamente **5,8 µs** por varredura completa a 50 MHz (~2.800× mais rápido que um quadro VGA de 16,6 ms).

```mermaid
stateDiagram-v2
    [*] --> INICIO_VARREDURA : rst = '1'
    INICIO_VARREDURA --> PROCESSA_CELULA : linha=0, coluna=0
    PROCESSA_CELULA --> PROCESSA_CELULA : grava memoria_tela(l, c)<br/>avanca coluna (0..31) e linha (0..8)
    PROCESSA_CELULA --> FIM_VARREDURA : coluna = 31 e linha = 8
    FIM_VARREDURA --> INICIO_VARREDURA : reinicia ciclo
```

Para cada célula `(varredura_linha, varredura_coluna)` pertencente a um tabuleiro ativo, o estado `PROCESSA_CELULA` decide a paleta e a letra em três casos:
- **Tentativa anterior (`indice_tentativa < linha_atual`):** lê `hist_analises(indice_tabuleiro * 9 + indice_tentativa)(indice_letra)`. Se for `ANALISE_NULA` (tabuleiro já havia vencido antes daquela tentativa), desenha `PALETA_BLOQUEADO & LETRA_VAZIA`; caso contrário, concatena `'0' & cor_da_analise & hist_palavras(...)`.
- **Linha atual (`indice_tentativa = linha_atual`):** se o tabuleiro já venceu (`vitorias_in(indice_tabuleiro) = '1'`), bloqueia visualmente a linha com `PALETA_BLOQUEADO & LETRA_VAZIA`; senão, renderiza `palavra_dig(indice_letra)` com `PALETA_CURSOR` (se `cursor_atual = indice_letra`) ou `PALETA_DIGITANDO`.
- **Tentativas futuras (`indice_tentativa > linha_atual`):** preenche com `PALETA_BLOQUEADO & LETRA_VAZIA`.

---

> [← Anterior: Arquitetura e Módulos](01-arquitetura-e-modulos.md) | [Voltar ao README](../README.md) | [Próximo: Testes e Simulações →](03-testes-e-simulacoes.md)
