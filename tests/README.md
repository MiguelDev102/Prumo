# Testes comportamentais

Execute no Windows PowerShell 5.1, com a conta normal e sem elevação:

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Test-Cleanup.ps1

O teste cria duas pastas descartáveis com nomes GUID (Prumo-Lab-*) diretamente sob %LOCALAPPDATA%\Temp e um arquivo sentinela separado. Nunca usa a própria TEMP como raiz de exclusão.

A bateria verifica:

- Prévia, serialização JSON, validade de dez minutos e uso único.
- Arquivos recentes, comuns antigos, ocultos, de sistema e somente leitura.
- Atributos incomuns, incluindo Temporary e NotContentIndexed.
- Arquivos bloqueados e alterações de metadados entre prévia e execução.
- Arquivo que desaparece depois da prévia.
- Negação de ACL para listagem e exclusão.
- Proteção contra prévia adulterada, caminhos externos e raiz junction/reparse point.
- Escopo limitado ao primeiro nível, recusa da TEMP real e incompatibilidade entre modos de teste/produção.

Ao final, o teste restaura as ACLs que alterou e tenta remover somente os laboratórios de nome exato que ele próprio criou. O sentinela externo confirma que a rotina não saiu do escopo.

O cenário de symlink pode aparecer como SKIP quando a configuração do Windows não permite criar links simbólicos. Não é uma falha do teste, mas também não deve ser apresentado como validado ponta a ponta.

O teste chama Invoke-PrumoCleanup somente com -TestMode. Não execute uma cópia modificada por terceiros sem revisar o código.
