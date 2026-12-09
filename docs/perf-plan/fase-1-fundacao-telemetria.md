# Fase 1 — Fundação O(1), Perfil `fast` e Telemetria (`perf10b-src`)

**Voltar ao índice:** [cpu-optimization-ab-plan-1.3.0.md](../cpu-optimization-ab-plan-1.3.0.md)

---

## 1. Objetivo

Eliminar locks e estruturas O(log N) / hash no hot path de descritores, habilitar compilação com fat LTO (`[profile.fast]`) e adicionar telemetria leve de CPU por thread (`LARP_CPU_REPORT=1`) para medir exatamente o que resta na `amd-1.3.0`.

---

## 2. Escopo Técnico (Arquivos e Símbolos)

### 1.1 `PR01 + PR02` — Estruturas O(1) em `descriptor/host.rs` e `shadow.rs`
- **Origem:** `E:\Projetos\ForkGTA\.refs\perf10b-src\tree\crates\larp-gpu\src\descriptor\host.rs` (e `shadow.rs`).
- **Alvo em `larp-amd`:** `crates/larp-gpu/src/descriptor/host.rs` (linhas ~128–135, ~1018–1070, ~1277–1315, ~4215–4255, ~5144+) e `crates/larp-gpu/src/shadow.rs`.
- **O que muda:**
  - Substituir `buffers: Mutex<BTreeSet<u32>>` e `changed: Mutex<HashSet<u32>>` por dois bitsets atômicos (`is_buffer: Box<[AtomicU64]>` e `changed: Box<[AtomicU64]>`) com `fetch_or`/`fetch_and` (atômico, sem corrida do PR01) e iterador `set_bits`.
  - Substituir o anel de 131.072 slots dinâmicos (`Vec<bool>`) por palavras `u64` com `free_run` / `set_run` (~64× menos acessos sob lock do heap).
  - Mover chamadas `regions::why` em `shadow.rs` para `#[cfg(feature = "diagnostics")]`.
  - Portar os testes de unidade do PR02 comparando o anel `u64` com o modelo antigo + teste de concorrência em 8 threads.
- **Env var:** nenhuma (sempre ativo).

### 1.2 `PR03` — Perfil de Compilação `fast`
- **Origem:** `E:\Projetos\ForkGTA\.refs\perf10b-src\tree\Cargo.toml` (linhas 75–82).
- **Alvo em `larp-amd`:** `Cargo.toml`.
- **O que muda:** adiciona `[profile.fast]` (`inherits = "release"`, `lto = "fat"`, `codegen-units = 1`).
- **Env var:** nenhuma.

### 1.3 `PR15 + PR14` — `LARP_CPU_REPORT=1` + `HEAVY_SCENE_SEEN`
- **Origem:** `E:\Projetos\ForkGTA\.refs\perf10b-src\tree\crates\larp-hle\src\cpureport.rs`, `larp-gpu/src/lib.rs`, `larp-hle/src/modules/dstorage.rs`.
- **Alvo em `larp-amd`:** novo módulo `crates/larp-hle/src/cpureport.rs` + integração em `larp-hle/src/lib.rs`, `larp-gpu/src/lib.rs` (`HEAVY_SCENE_SEEN`) e remoção de `#[cfg(feature = "diagnostics")]` em `depth_now()` (`dstorage.rs`).
- **O que faz:** a cada 5 s mede `GetThreadTimes` (user + kernel) de cada thread do processo, agrupa por descrição (`GetThreadDescription`) + endereço inicial (`title+0x...` ou módulo) e marca threads `SERIAL` (>900 ms/s). Ao sair pelo menu, imprime a média da cena pesada. Custo: ~0,1 ms / 5 s.
- **Env var:** `LARP_CPU_REPORT=1` (diagnóstico opt-in, custo zero quando desligado).

---

## 3. Verificação e Matriz A/B

### Verificação de Build e Testes
```powershell
cargo test -p larp-gpu -p larp-hle
$env:RUSTFLAGS = "-C target-cpu=x86-64-v3"
cargo build --profile fast -p larp
```

### Matriz A/B
| ID | Build / Variáveis | O que valida |
|---|---|---|
| `1a-fast` | `amd-1.3.0` + Fase 1 (`--profile fast`, `DS4`) | Confirma ganho/paridade vs `0b-ds4`, `cargo test` verde, zero regressão |
| `1b-cpureport` | `1a-fast` + `LARP_CPU_REPORT=1` | Mapeia threads `SERIAL` e divisão de CPU na `amd-1.3.0` para guiar a Fase 3 |

---

## 4. Critérios de Aceite

- Todos os testes de `descriptor/host.rs` (incluindo `legacy_windows_blobs_are_ignored_and_incomplete_identity_reuses_only_memory` e os testes novos do anel `u64`) passando.
- `1a-fast` igual ou melhor que `0b-ds4` em `ms/frame` (7.000 draws) e sem instabilidade.
- Log de `1b-cpureport` salvo como referência antes de iniciar a Fase 2 e Fase 3.
