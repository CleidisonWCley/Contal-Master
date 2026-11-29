# V0.16.19 (proposta) — Limpeza de resíduos de TI nos minigames

Base: 0.16.17. **Não testado no Godot** (sem Godot neste ambiente): os scripts foram conferidos quanto ao balanceamento de delimitadores e os dados de reserva foram validados por script. Jogue ao menos uma rodada de cada minigame afetado.
**A versão do jogo não foi alterada** (`project.godot` não veio no pacote analisado). Se for publicar como 0.16.19, suba nos três lugares do `CRONOGRAMA_VERSOES.md`.

## Diagnóstico
Os 4 bancos JSON (`scripts/core/data/`), tutoriais, diálogos, debriefs, lore e `web/shell.html` já estavam limpos. Os resíduos do tema antigo (Party Pascal / TI) estavam **dentro dos scripts**, como conteúdo de reserva que só aparece se o banco não carregar, mais textos genéricos e comentários herdados.

## O que mudou
| Arquivo | Mudança |
|---|---|
| `scenes/minigames/showdobilhao/ShowDoBilhao.gd` | `ALL_QUESTIONS` (LIFO, SQL, governança de TI...) trocado por 9 itens de auditoria copiados de `quiz_auditoria.json` |
| `scenes/minigames/perseguicao/Perseguicao.gd` | `ALL_INCIDENTS` (backup, phishing, API...) trocado por 9 itens da versão rápida do quiz; `ACTION_EXPLANATIONS` (só TI) removido |
| `scenes/minigames/maletacerta/MaletaCerta.gd` | `ALL_CHALLENGES` (Scrum, SELECT, MFA...) trocado por 9 dilemas de `dilemas.json`; `SOLUTION_EXPLANATIONS` removido |
| `scenes/minigames/batalhanaval/BatalhaNaval.gd` | `THREAT_BANK` (Loop Infinito, SQL sem WHERE, Phishing...) trocado por 12 ameaças de `matriz_riscos.json`, com explicação |
| `scenes/minigames/roletarisco/RoletaRisco.gd` | 32 eventos de TI (deploy, commit, POO...) trocados por 16 eventos de revisão; `_compact_event_name` sem o mapa de nomes de TI; textos padrão sem "técnico/projeto" |
| `scenes/minigames/desviologico/DesvioLogico.gd` | "decisão/caminho técnico" → "decisão/caminho ético" (os dilemas são de ética e independência) |
| `scripts/autoloads/AchievementManager.gd` | Conquista `sistema_intacto`: título "Integridade Intacta!" e descrição sem "no sistema" (id e ícone mantidos; o save não é afetado) |
| `ButtonStyles.gd`, `ScoreManager.gd`, `StageTransition.gd` | Comentários sem "Pygame" e "letras de TI" |

## Para remover do projeto (não cabe em ZIP de arquivos atualizados)
`scripts/ui/BaseMinigame.gd` e `scripts/ui/BaseMinigame.gd.uid`: placeholder da V0.1.0 ("mecânica fiel do Pygame será portada"), sem nenhuma referência no projeto.

## Mantido de propósito
- `Paths.LEGACY_SAVE_*` (`party_pascal_*.json`): migração de saves antigos.
- `docs/legado_party_pascal/`: arquivo histórico, não editar.
- Nomes de arquivos de assets (ex.: `sistema_intacto.png`): renomear exigiria reimportar no Godot.
- "sistema de qualidade", "banco de dados" (créditos) e "backup" (cópia de save corrompido): termos legítimos, não são TI temática.

## Como testar
1. Rode cada minigame nas 3 dificuldades: perguntas, feedback e fim devem ser normais (o banco oficial continua sendo a fonte).
2. Teste a reserva: renomeie temporariamente um JSON de `scripts/core/data/`; o minigame correspondente deve abrir com conteúdo de auditoria, sem tema de TI. Restaure o arquivo.
3. Conquistas: título novo aparece como "Integridade Intacta!".
