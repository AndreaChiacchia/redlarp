# Fase 2 — Otimizações de Scheduling (`perf10b-src`) e Proteção de Áudio

**Voltar ao índice:** [cpu-optimization-ab-plan-1.3.0.md](../cpu-optimization-ab-plan-1.3.0.md)

---

## 1. Objetivo

Portar os 3 ajustes de scheduling que entregaram ~13% de redução de frame time no `perf9` (`48,6 → 42,1 ms`), isolando cada um em A/B e garantindo **áudio 100% limpo** em 4C/8T saturado.

> **Correção da premissa (2026-12-09):** o handout da `perf9` (`.refs/perf10b-src/HANDOUT-fork-local-perf9.md`, l.122–126 e l.223) **não** registra corte de áudio com `LARP_RECORD_PRIORITY=1` — o PR07 consta como a melhor configuração medida. O corte documentado foi com `LARP_FRAME_AHEAD` (perf5, já descartado). O risco de `HIGHEST` para o áudio continua plausível em 4C/8T (job workers do título já em `HIGHEST`), por isso a matriz mantém `2d` com controle de XMA, mas a hipótese precisa ser confirmada no log, não assumida.

---

## 2. Escopo Técnico

### 2.1 `PR04` — `LARP_PRIORITY_BOOST` (`keep`)
- **Origem:** `E:\Projetos\ForkGTA\.refs\perf10b-src\tree\crates\larp-hle\src\modules\placement.rs` (linhas 574–693).
- **Alvo em `larp-amd`:** `crates/larp-hle/src/modules/placement.rs`.
- **O que faz:** intercepta `SetProcessPriorityBoost`; quando o título pede para desabilitar o boost (`disable != 0`), responde `1` sem repassar ao Windows, mantendo o wake boost ativo.
- **Plano de promoção (`AGENTS.md`):** se confirmado em A/B sem regressão, promover para padrão (ou manter flag só durante A/B e remover depois).

### 2.2 `PR05` — `LARP_JOIN_WAKE` + `hookguard` + `graphnodes`
- **Origem:** `E:\Projetos\ForkGTA\.refs\perf10b-src\tree\crates\larp-hle\src\{joinwake.rs, hookguard.rs, graphnodes.rs}`.
- **Alvo em `larp-amd`:** novos módulos em `crates/larp-hle/src/` + registro em `lib.rs` / `runtime.rs`.
- **O que faz:** acorda workers dormindo dos pools 0 e 1 na entrada de `TaskGraph_WaitAndReset` (`0x145098940`) quando há jobs na fila. Só ativa após validação byte-a-byte do binário conhecido e protege os ganchos com `catch_unwind` (`hookguard`).
- **Ganho esperado:** `-2,0` a `-2,3 ms/frame` (maior ganho isolado do `perf9`).

### 2.3 `PR07` — `LARP_RECORD_PRIORITY` (com mitigação de áudio)
- **Origem:** `E:\Projetos\ForkGTA\.refs\perf10b-src\tree\crates\larp-hle\src\modules\placement.rs` (linhas 696–808).
- **Alvo em `larp-amd`:** `crates/larp-hle/src/modules/placement.rs`.
- **O que faz:** identifica as threads de render (`0x23cefb0`) e gravação (`0x43c4140`) pelo trampoline (`0x2215ea0`, validado byte-a-byte) e aplica a prioridade alvo **na criação** (thread ainda suspensa em `CreateThread`) e de novo a cada `SetThreadPriority` do título que peça menos que o alvo. Resumo na saída: threads vistas, pedidos, elevações.
- **Modo `report`:** registra todo `SetThreadPriority` do título com a origem da thread (`entry title+0x… via trampoline` ou `start title+0x…` / endereço fora da imagem) e a prioridade pedida — é o que identifica a thread de mix/áudio do título para uma eventual proteção dirigida.
- **Risco a verificar (não confirmado na `perf9`):** com `THREAD_PRIORITY_HIGHEST` (`2`), em 4C/8T saturado, a thread de áudio do título pode perder CPU quando o FPS cai (ver correção da premissa no §1).
- **Variação para o nosso A/B:** comparar `ABOVE_NORMAL` (`1`) e `HIGHEST` (`2`); o decoder XMA fica no padrão (`LARP_XMA_PRIORITY=1`) salvo no `2d-xma-high`. Proteção adicional (thread de mix do título, decode Opus assíncrono em `apu.rs` como `VICTORY_APU_ASYNC`) só depois do `report` apontar a thread.

---

## 3. Matriz A/B da Fase 2 (Sobre a Base da Fase 1)

**Regras de medição:**
- Rodar `LARP_JOIN_WAKE=report` antes do `2b` para confirmar margem no contador `"a wake could help"`.
- **Nunca** medir A/B com `LARP_GRAPH_NODES=report` (adiciona ~7 ms na mediana).
- Usar `LARP_CPU_REPORT=1` em todas as runs (identifica a thread de áudio do título e serialização).

| ID | Variáveis | O que isola |
|---|---|---|
| `2a-boost` | `LARP_PRIORITY_BOOST=keep` | Impacto isolado do wake boost |
| `2b'-joinwake` | `LARP_JOIN_WAKE=1` | Ganho isolado do `JOIN_WAKE` sem `LARP_PRIORITY_BOOST` (se `2b' ≈ 2b`, remover `PRIORITY_BOOST`) |
| `2b-joinwake` | `2a` + `LARP_JOIN_WAKE=1` | Ganho do `JOIN_WAKE` + `boost` sem alterar prioridades de thread |
| `2c-recprio-above` | `2b` (ou `2b'`) + `LARP_RECORD_PRIORITY=above` (`1`) | Testa se `ABOVE_NORMAL` dá ganho de FPS/1% low **sem cortar áudio** |
| `2d-recprio-high` | `2b` (ou `2b'`) + `LARP_RECORD_PRIORITY=1` (`HIGHEST=2`) + `LARP_XMA_PRIORITY=1` | Reproduz `perf9` com XMA no padrão (`1`) para checar se `HIGHEST` corta áudio |
| `2d-xma-high` | `2d` com `LARP_XMA_PRIORITY=2` | Compara se elevar o decoder XMA protege o áudio caso `2d` corte |
| `2e-relay-prio` | `2c` + relay/submissão do layer em `ABOVE_NORMAL`/`HIGHEST` *(se `2c` não render)* | Testa prioridade das threads de submissão do `larp-gpu` (ideia `VICTORY_LANE_PRIORITY`) |

---

## 4. Critérios de Aceite

- `2b-joinwake` deve entregar redução mensurável de `ms/frame` (>1 ms) sem cortes de áudio e sem falhas de hook.
- `2c` ou `2d` só é promovido se melhorar `ms/frame` / `1% low` **com áudio 100% limpo** na cena pesada. Caso `HIGHEST` corte o áudio e `ABOVE_NORMAL` não ajude, manter apenas `2b` (`boost + joinwake`).
- Flags A/B que não forem promovidas devem ser removidas antes de fechar o PR final (conforme `AGENTS.md`).
