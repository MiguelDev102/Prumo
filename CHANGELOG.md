# Changelog

## 2.0.0 — 2026-12-09

### Segurança e limpeza
- Substituída a limpeza recursiva de TEMP do usuário + TEMP do Windows por uma regra limitada à raiz da TEMP local da conta.
- Introduzida prévia separada da execução, com confirmação explícita, expiração em dez minutos e uso único.
- Criada uma lista permitida estrita: somente o atributo isolado Archive ou Normal é elegível; qualquer combinação, atributo especial ou bit desconhecido é ignorado.
- Arquivos recentes, ocultos, de sistema, somente leitura, temporários especiais, offline/nuvem, compactados, criptografados e links/reparse points ficam fora.
- Os atributos são comparados com a prévia, assim como tamanho e data de modificação; uma mudança invalida o candidato.
- A execução volta a validar caminho/raiz e não permite que uma prévia adulterada redirecione a exclusão para fora da pasta autorizada.
- Arquivos bloqueados, sem permissões ou alterados após a prévia são ignorados e registrados.
- Criado módulo de limpeza separado para facilitar testes.
- Criado teste comportamental em pastas descartáveis, incluindo ACLs, arquivo bloqueado, arquivo alterado depois da prévia, atributos especiais, subpastas e prévia expirada.

### Interface e documentação
- Atualizada a versão visível para 2.0.0.
- Adicionadas explicações de uso por tooltips e atalho de guia.
- A limpeza passa a exibir quantidade, estimativa e primeiros nomes antes de pedir confirmação.
- Atualizados metadados do executável.
- Criados README, guia de usuário, changelog, política de segurança e checklist de release.

### Limites explícitos
- Não há promessas de aumento de FPS ou desempenho.
- Não há alterações automáticas em Registro, serviços, Defender, Windows Update, drivers, GPU/VRAM, boot ou energia.
- A análise de arquivos continua somente leitura e limitada por tempo/quantidade.

## 1.0.0
- Primeira versão da interface WinForms e rotinas iniciais de diagnóstico, limpeza, auditoria e relatório da bateria.
