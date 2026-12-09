# Fase 0 — Baseline na `amd-1.3.0` e Protocolo de Teste A/B

**Voltar ao índice:** [cpu-optimization-ab-plan-1.3.0.md](../cpu-optimization-ab-plan-1.3.0.md)

---

## 1. Regras do Protocolo A/B

1. **Build única de comparação:**
   ```powershell
   $env:RUSTFLAGS = "-C target-cpu=x86-64-v3"
   cargo build --profile fast -p larp
   ```
   *(Na Fase 0, enquanto `[profile.fast]` ainda não foi adicionado, usar `--release` como referência inicial e depois revalidar com `--profile fast` na Fase 1.)*  
   **Nunca** comparar FPS usando `--features diagnostics` (overhead de ~50%).
2. **Duas execuções por perfil:**
   - A 1ª execução aquece o cache após troca de binário.
   - **Apenas a 2ª execução** entra na tabela comparativa.
3. **Mesma carga e cena:**
   - Mesma rota dirigindo (2–3 minutos em área pesada), mesmo horário de jogo/clima quando possível, mesmo perfil gráfico (ex.: `PS5 Pro-perf`, 1080p FSR Quality).
   - Quando `LARP_CPU_REPORT=1` estiver ativo, **sair pelo menu** do jogo para gravar a média da cena pesada no log.
4. **Métricas obrigatórias:**
   - `ms/frame` normalizado para **7.000 draws** (regressão linear nos segundos com ≥ 3.000 draws; ruído esperado `±1,0 ms`).
   - FPS médio, **10% piores** e **1% low**.
   - **Áudio:** verificar explicitamente se há cortes/estalos sob queda de FPS.
   - **Estabilidade:** zero `0x887A0005` / `0x887A0006` (device removed) e zero artefato visual (GI, sombras, HUD).
5. **Política do `AGENTS.md`:**
   - Toda variável `LARP_*` usada para A/B é temporária. Após os testes, cada otimização deve ser **promovida a padrão** (ou gated por `is_amd()` / assinatura do binário) ou **removida**.

---

## 2. Matriz A/B da Fase 0 (Sem Alterar Código)

| ID | Configuração | O que responde |
|---|---|---|
| `0a-base` | Padrão da `amd-1.3.0` | Baseline atual de FPS, `ms/frame` e áudio |
| `0b-ds4` | `LARP_DSTORAGE_WORKERS=4` | Confirma se 4 workers segue superior ao padrão automático em 4C/8T |
| `0c-copymemo` | `LARP_DSTORAGE_WORKERS=4`, `LARP_COPY_MEMO=1` | Valida se `#1291` traz algum ganho na `amd-1.3.0` (antes deu 0 ganho; confirmar antes de descartar de vez) |

---

## 3. Critério de Saída da Fase 0

- Baseline registrada com média normalizada a 7.000 draws, `1% low` e `LARP_DSTORAGE_WORKERS` ótimo definido para servir de controle fixo nas Fases 1, 2 e 3.
