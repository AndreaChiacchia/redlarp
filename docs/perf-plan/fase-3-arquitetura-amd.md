# Fase 3 — Otimizações Arquiteturais e Referências Externas

**Voltar ao índice:** [cpu-optimization-ab-plan-1.3.0.md](../cpu-optimization-ab-plan-1.3.0.md)

---

## 1. Objetivo

Atacar os gargalos estruturais que permanecem mesmo após `1.3.0`, `Fase 1` e `Fase 2` (confirmados na `perf7-cpu-diag` e nos documentos de referência):
- Tradução/revalidação repetida de tabelas entre command lists (~90% sem alteração).
- Varredura single-thread de ~5.300 `buffer_slots` quando apenas ~500 mudam (~25 ms em diag).
- Custo de GPU/CPU em root signatures AMD e criação de buffers UAV no detile.

Cada item desta fase deve ser implementado e medido **em PR/branch separado**, sempre guiado pelos números de `1b-cpureport`.

---

## 2. Candidatos e Matriz A/B

### 3A — AMD Root Signatures (`ROOT_CONSTANTS_FIRST` + `ROOT_DENY_UNUSED`)
- **Origem:** `E:\Projetos\ForkGTA\.refs\RedHex-Claude-Handoff-2026-12-04` (`CLAUDE-HANDOFF.md` linhas 71–79; `fork-snapshot\crates\redhex-gpu\src\root.rs` e `signature.rs`).
- **O que faz:** reordena constantes quentes para os primeiros DWORDs da root signature (reduzindo spills acima do orçamento de 13 DWORDs) e nega visibilidade (`SHADER_VISIBILITY` / `DENY_*`) para estágios não usados.
- **Resultado medido no RedHex (RDNA4):** frametime `-23%` (`96,3 → 73,8 ms`), GPU cadence `-32%`, jitter p95 `-89%` (`373,46 → 42,49 ms`).
- **Regra (`AGENTS.md`):** portar **atrás de `is_amd()`** para não alterar o comportamento de NVIDIA `main`.
- **A/B (`3a-root-amd`):** vencedor da Fase 2 vs `+3A` (medir também em `2c`/`2b` com `LARP_CPU_REPORT=1` e p95 frame time).

### 3B — Cache Inter-Listas de `stage_lists` (`State::stand` em `draw.rs`)
- **Origem:** nota de análise do RedLarp + `RedHex-Claude-Handoff` (#53).
- **Alvo em `larp-amd`:** `crates/larp-gpu/src/draw.rs` (`stage_lists` / `State::stand`, linhas ~5295–5415).
- **Problema atual:** `built` é local a cada `State` (por command list), fazendo as 8 threads reconstruírem as mesmas tabelas no primeiro bind de cada lista.
- **Abordagem:** compartilhar tabelas imutáveis entre listas/quadros por `(heap, table_addr, layout, write_gen)`, invalidando somente quando houver escrita nos slots cobertos (usando o rastreio de geração/bitset `changed`).
- **A/B (`3b-shared-tables`):** testar inicialmente atrás de flag experimental para validar zero corrupção visual antes de promover.

### 3C — Varredura Paralela e Incremental de `buffer_slots` / `heap_buffers`
- **Origem:** `perf7-cpu-diag` (25 ms em 1 thread varrendo 5.300 views quando só ~500 mudam; caminho paralelo parado com `0 tarefas`).
- **Alvo em `larp-amd`:** `crates/larp-gpu/src/descriptor/host.rs` (`buffer_slots` / `buffer_changes`) + chamadores em `host.rs`.
- **Abordagem:** aproveitar o bitset atômico `changed` (portado na Fase 1) para processar apenas slots alterados quando válido, e destravar/balancear a distribuição entre workers.
- **A/B (`3c-parallel-bufslots`):** medir queda de CPU na thread serial de submissão via `LARP_CPU_REPORT=1`.

### 3D — Reuso de UAV Linear no Detile + `LARP_FILES_BUFFERED`
- **Origem:**
  - `MASTER-PLANO-COMPLETO.md` (linha 46, padrão Darner em `texture.rs`): pool de buffers UAV potência-de-2 (`64 KiB–64 MiB`, limite ocioso com trim sob pressão) para reduzir chamadas `uav_buffer` durante streaming.
  - `E:\Projetos\ForkGTA\.refs\perf10b-src\tree\crates\larp-hle\src\modules\files\opens.rs`: `LARP_FILES_BUFFERED` remove `FILE_FLAG_NO_BUFFERING` e aplica `FILE_FLAG_SEQUENTIAL_SCAN` em leituras do título fora do DirectStorage.
- **A/B (`3d-uav-pool` / `3d-files-buffered`):** testar isoladamente em rotas com streaming pesado (movimento rápido / carregamento de área) observando RAM, VRAM e pop-in.

### 3E — Coerência por Página de 4 KiB (`shadow.rs` / `watch.rs`)
- **Origem:** nota de análise do RedLarp (modelo shadPS4: bitmap de 4 KiB + ownership de 1 buffer por faixa de páginas).
- **Critério de entrada:** **só iniciar** se, após 3A–3C, `LARP_CPU_REPORT=1` + `diagnostics` ainda apontarem `readable()` / `preparing` como gargalo dominante. Exige refactor extenso e validação rigorosa de D3D12/DRED.

---

## 3. Critérios Gerais de Aceite da Fase 3

- Cada subitem (`3A`, `3B`, `3C`, `3D`) deve ter PR próprio (mantendo `git bisect` limpo).
- Incluir evidência before/after (FPS, `ms/frame` normalizado a 7.000 draws, p95/1% low, `LARP_CPU_REPORT=1`) e teste unitário de regressão para o invariante alterado.
