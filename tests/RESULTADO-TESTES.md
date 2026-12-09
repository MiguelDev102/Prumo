# Resultado da bateria comportamental — 2026-12-09

## Resultado

- **31 testes aprovados**
- **0 falhas**
- **1 cenário ignorado**
- **Código de saída: 0**
- **Ambiente:** Windows PowerShell 5.1, conta normal, sem elevação.
- **Execuções:** pasta de projeto original e cópia de preparação da branch release/v2.0.0.

## Cenários aprovados

### Escopo e prévia
- A enumeração não percorre subpastas.
- Arquivos recentes não entram nos candidatos.
- Arquivos comuns antigos entram na prévia.
- Arquivos externos aos laboratórios não são listados.
- A prévia pode ser serializada e reaberta por JSON.
- O modo de teste não aceita a TEMP real como raiz.
- Uma prévia criada em modo diferente é recusada.
- Uma prévia expirada é recusada.

### Atributos e mudanças
- Arquivos ocultos, de sistema e somente leitura ficam fora da lista.
- Atributos Temporary e NotContentIndexed são tratados como especiais.
- Uma alteração no atributo depois da prévia invalida o candidato.
- Alteração da data de modificação após a prévia impede a remoção.
- Pastas e arquivos em subpastas permanecem intactos.
- Uma raiz que é junction/reparse point é recusada.

### Bloqueios, permissões e erros
- Arquivo aberto com compartilhamento exclusivo permanece intacto.
- Negação de DELETE no arquivo e DELETE_CHILD no diretório impede a exclusão.
- Falha de permissão é registrada como item ignorado.
- Falha de listagem por ACL é capturada sem exclusão.
- Arquivo que desaparece depois da prévia é registrado sem interromper a tarefa.
- Prévia adulterada não consegue redirecionar a remoção para fora da raiz autorizada.
- O resultado registra os itens ignorados.
- Um arquivo elegível do próprio laboratório é removido, confirmando o caminho de sucesso.

### Integridade do laboratório
- O arquivo sentinela fora dos laboratórios permaneceu intacto.
- As ACLs alteradas no cenário de permissões foram restauradas.
- As duas pastas descartáveis foram removidas ao final.

## Cenário ignorado

**Link simbólico de arquivo:** o Windows/conta atual não permitiu criar esse tipo de link. Por isso, o teste de arquivo symlink foi marcado como SKIP. A inspeção do código confirma a exclusão de ReparsePoint, e o teste comportamental de uma raiz junction/reparse point passou. Isso não substitui a execução ponta a ponta com um symlink de arquivo em outra conta/instalação que permita criá-lo.

## Escopo e ressalvas

- Nenhum arquivo da TEMP real foi removido.
- Nenhum serviço, Registro, Defender, Firewall, atualização, driver, boot ou plano de energia foi alterado.
- Os arquivos criados pelo teste eram descartáveis, identificados por GUID, sob a TEMP local.
- Os testes cobrem esta instalação e esta conta; não comprovam compatibilidade com toda instalação do Windows 10/11.
- A verificação reduz o risco, mas não elimina a pequena janela de corrida entre validar um arquivo e removê-lo.
- A idade de sete dias, sozinha, não prova que um temporário deixou de ser necessário. A confirmação humana continua obrigatória.

## Como repetir

Execute no Windows PowerShell 5.1, sem elevação:

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\\tests\\Test-Cleanup.ps1
