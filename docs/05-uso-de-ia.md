# 5. Uso de Inteligência Artificial no Projeto

> [← Anterior: Experimentos e Evolução](04-experimentos-e-evolucao.md) | [Voltar ao README](../README.md)

Usamos ferramentas de IA ao longo do projeto para tirar dúvidas de VHDL, acelerar partes repetitivas (testbenches, scripts de conversão e simulador) e organizar esta documentação no GitHub. O planejamento dos módulos, as interfaces, a lógica do jogo e os ajustes no ISE foram feitos pelo grupo, revisando tudo o que a IA devolvia.

---

## 5.1. Divisão do Trabalho

| Parte do Projeto | Grupo | IA |
| :--- | :--- | :--- |
| **Código VHDL** | Planejamento dos módulos, FSMs, regras do jogo, escrita de boa parte do código e revisão de tudo. | **Gemini:** dúvidas de boas práticas em VHDL, ajuda em blocos que conhecíamos menos (como o LFSR), ajustes em códigos já prontos e tradução para VHDL de lógicas rascunhadas em Python como pseudocódigo. |
| **Sprites e palavras** | Desenho manual das *pixel arts* `16×16` das letras e critérios da lista de palavras. | **Gemini / Antigravity (`agy`):** script em Python para converter as *pixel arts* em `0`s e `1`s e filtragem/conversão binária das 1.024 palavras. |
| **Testbenches** | Casos de teste, escrita do *golden model* em Python (conferido contra outras implementações) e leitura das ondas no ModelSim. | **Gemini:** escrita de testbenches mais longos, uso de `STD.TEXTIO` (que não dominávamos) e adaptação do [`tb/display.html`](../tb/display.html) a partir do `fcayci/vhdl-display-simulator`. |
| **Simulador em tempo real** | Testes de jogabilidade nos 3 modos sem a placa. | **Antigravity (`agy`) + Craft Anything:** compilação do VHDL para C++ (GHDL + Verilator), API HTTP local e interface para jogar pelo teclado do PC. |
| **Síntese no ISE e placa** | Compilação no ISE, redução de área na aula prática e testes na Spartan-3AN. | **Antigravity (`agy`):** ajuda na leitura do `.mrp` (para ver as BRAMs livres) e organização da pasta limpa de `.vhd` para importar no ISE. |
| **GitHub e diagramas** | Anotações do projeto, registro das práticas e revisão final. | **Gemini / Antigravity (`agy`):** organização do repositório, diagramas em Mermaid e escrita do `README.md` e de `docs/`. |

---

## 5.2. Onde Ajudou

- **Dúvidas e aprendizado de VHDL:** serviu para consultar boas práticas, entender blocos como o LFSR e passar para VHDL lógicas que rascunhávamos antes em Python como pseudocódigo.
- **Testbenches longos e `TEXTIO`:** poupou tempo digitando sequências grandes de entradas no ModelSim e lidando com `STD.TEXTIO` (tanto nos vetores do teste de 59.049 casos do `Analista_Termo` quanto na gravação dos frames VGA).
- **Scripts de conversão:** ajudou a fazer o script em Python que transformou nossas *pixel arts* dos sprites em `0`s e `1`s, além de filtrar e codificar em 25 bits as 1.024 palavras.
- **Testes fora da placa:** permitiu montar rápido o [`tb/display.html`](../tb/display.html) (com exportação em GIF) e o simulador em tempo real (GHDL + Verilator + Craft Anything).
- **Leitura do `.mrp` do ISE:** ajudou a ler o relatório de *Map* e ver que sobravam 19 BRAMs livres, mostrando que dava para subir o banco para 1.024 palavras sem gastar Slices extras.

---

## 5.3. Onde Não Foi Boa

- **Não prever o estouro no *Map* (163%):** mesmo depois de revisar o projeto com a IA e perguntar se caberia na Spartan-3AN, ela não avisou do problema. A conta dela olhou quase só para o armazenamento da matriz `40 × 30` e ignorou o peso da lógica de multiplexação para o `Controlador_VGA`. O erro só apareceu no *Map* do ISE e o grupo precisou resolver na hora mudando para `9 × 32` (63%).
- **Pensar como software em vez de hardware:** várias vezes a IA tratou VHDL como programação sequencial e sugeriu laços `for` enormes, exigindo correção constante do grupo.
- **VHDL-93 no ISE:** quando escrevemos o histórico de análises como array em 3 dimensões, funcionava no ModelSim e a IA não percebeu que o VHDL-93 do ISE rejeitaria a estrutura na síntese — tivemos que trocar para um vetor de 36 posições.

---

## 5.4. Resumo

A IA funcionou bem para consulta, testbenches, scripts de apoio, simulador e documentação. Já nos pontos ligados à síntese no ISE (multiplexação, área em Slices, VHDL-93 e escrita voltada para hardware), ela falhou em problemas críticos que dependeram da análise e correção do grupo.
