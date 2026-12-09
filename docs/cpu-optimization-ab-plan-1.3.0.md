# Plano de Otimização de CPU e Matriz A/B — `amd-1.3.0` (Índice)

**Base:** branch `amd-1.3.0` (`v1.3.0-amd-rc.2-66-g7eeca33b`)  
**Objetivo:** eliminar gargalos de CPU por quadro mantendo estabilidade, qualidade visual (RT/GI/HUD), áudio limpo e conformidade com `AGENTS.md` (commits focados, sem env-var sprawl, workarounds AMD atrás de `is_amd()`, testes de regressão).

---

## Documentos por Fase

1. **[Fase 0 — Baseline e Protocolo A/B](perf-plan/fase-0-baseline.md)**  
   Regras de compilação, aquecimento de cache, normalização a 7.000 draws e medição inicial na `amd-1.3.0` pura (`base`, `LARP_DSTORAGE_WORKERS=4`, `LARP_COPY_MEMO=1`).
2. **[Fase 1 — Fundação O(1), Perfil `fast` e Telemetria](perf-plan/fase-1-fundacao-telemetria.md)**  
   `PR01+PR02` (bitsets atômicos e anel `u64` em `descriptor/host.rs`), `PR03` (`[profile.fast]`) e `PR15+PR14` (`LARP_CPU_REPORT=1` + `HEAVY_SCENE_SEEN`).
3. **[Fase 2 — Scheduling do Título e Proteção de Áudio](perf-plan/fase-2-scheduling.md)**  
   `PR04` (`LARP_PRIORITY_BOOST=keep`), `PR05` (`LARP_JOIN_WAKE=1` + `hookguard`) e `PR07` (`LARP_RECORD_PRIORITY`, com A/B para evitar o corte de áudio da `perf9`).
4. **[Fase 3 — Otimizações Arquiteturais e Referências Externas](perf-plan/fase-3-arquitetura-amd.md)**  
   AMD Root Signatures (`ROOT_CONSTANTS_FIRST` + `ROOT_DENY_UNUSED`), cache inter-listas de `stage_lists` (`State::stand`), varredura paralela/incremental de `buffer_slots`, reuso de UAV linear + `LARP_FILES_BUFFERED`, e coerência por página de 4 KiB.

---

## Resumo do que já está na `amd-1.3.0` (não re-portar)

- **Upstream já incluso:** `#1587`, `#1602`, `#1717`, `#1434`, `#1419`, `#2007`, `#2100`, `#1526`, `#1537`, `#1765`, `#1291`, `#709`, `v1.2.6-rc.1`, `v1.2.6-rc.2`, `#3251`, `#2586`, `#2206`, `#3901`, `#3565`.
- **Table lists (`stage_lists` / `State::stand`):** já cacheiam tabelas por command list em `crates/larp-gpu/src/draw.rs`.
- **DirectStorage:** `dstorage_workers_for` já existe em `crates/larp-hle/src/modules/dstorage.rs`.

## Itens Descartados (não testar novamente)

- `barriers::drawn` (`FxHash`/`ahash`): já está atrás de `#[cfg(feature = "diagnostics")]` em `draw.rs`.
- `LARP_SUBRENDER_WORKERS=5/6`, `LARP_DESCRIPTOR_STRIPES`, `LARP_COPY_SLAB`, `LARP_FRAME_AHEAD`, `#608` (`perf2`).
- `LARP_CULL_FIRST`, `LARP_COMPILE_ASYNC`, `LARP_DSTORAGE_PREFETCH_MB`, `LARP_RT_STRUCT_CACHE`, `LARP_RANGE_LOCK`, `LARP_RECSET_GUARD`, `LARP_BUFFER_AHEAD`.
- Pular `owned_use`/`refresh` entre command lists (risco de use-after-free / device removal).
