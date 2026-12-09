# Segurança e comportamento — Prumo 2.0.0

## Modelo de execução

Prumo roda com as permissões da conta atual (asInvoker) e não solicita elevação UAC automaticamente. Não execute como administrador para tentar remover arquivos ignorados. Privilégios adicionais não tornam um temporário seguro para apagar.

O aplicativo não instala serviços, tarefas agendadas, drivers ou módulos. Não transmite relatórios e não precisa de conexão com a internet durante o uso.

## Limpeza de temporários

A limpeza exige duas etapas independentes: prévia e confirmação explícita. A implementação fica em src/Prumo.Cleanup.psm1.

A única raiz aceita em uso normal é %LOCALAPPDATA%\Temp da conta atual. A rotina não aceita caminhos arbitrários, não usa %WINDIR%\Temp e não percorre subpastas. Uma raiz marcada como reparse point/junction é recusada.

### Critérios de elegibilidade

Um candidato precisa ser um arquivo diretamente na raiz TEMP autorizada, modificado há mais de sete dias e com atributo exatamente comum: Archive ou Normal. Qualquer combinação, atributo especial ou bit desconhecido é tratado como não elegível.

Ficam fora:
- Pastas, subpastas e arquivos recentes.
- Arquivos ocultos, de sistema, somente leitura, dispositivos e links/reparse points.
- Arquivos temporários especiais, esparsos, compactados, offline, criptografados, não indexados ou com atributos de nuvem/recall.
- Qualquer combinação ou estado de atributos que não corresponda exatamente a Archive ou Normal.
- Arquivos fora da raiz permitida, ausentes ou modificados depois da prévia.

### Confirmação e revalidação

A prévia informa quantidade, estimativa de espaço, itens ignorados e alguns nomes. A pessoa precisa confirmar separadamente. A prévia expira em dez minutos e só pode ser usada uma vez.

Antes de cada remoção, o módulo revalida raiz, nome/caminho, idade, atributos, tamanho e data de modificação. Tenta abrir o arquivo com compartilhamento exclusivo; arquivos em uso, bloqueados ou sem permissões são ignorados e registrados. Uma prévia adulterada não pode apontar a execução para fora da raiz autorizada.

A prévia intermediária fica em %LOCALAPPDATA%\Prumo\PendingCleanup, com nome GUID. A interface remove o arquivo de prévia após cancelamento ou tentativa de execução.

### Riscos e limites

A idade, mesmo superior a sete dias, não prova que o arquivo deixou de ser necessário ao aplicativo que o criou. Feche programas que estejam instalando, atualizando ou exportando arquivos antes de confirmar. Revise os nomes e a estimativa apresentados na janela.

A verificação exclusiva reduz a chance de remover arquivo aberto, mas não é uma operação atômica: existe uma pequena janela entre a validação e a exclusão. Nenhum mecanismo local consegue prometer risco zero em todos os sistemas de arquivos e condições de corrida.

## Testes comportamentais

Em 2026-12-09, a bateria executada nesta máquina/conta terminou com **31 aprovados, 0 falhas e 1 cenário ignorado**. Passaram testes de arquivos bloqueados, ACL de listagem e exclusão, atributos incomuns, prévia alterada/adulterada/expirada, desaparecimento de arquivos, escopo limitado e junction/reparse point.

O teste de criação de symlink de arquivo foi ignorado porque a configuração/permissão desta conta não permitiu criar o link. Consulte tests/RESULTADO-TESTES.md para a lista e as ressalvas. Os laboratórios foram removidos e as ACLs restauradas; nenhum arquivo da TEMP real foi removido.

## Outras funções

- **Visão geral:** consulta dados locais do Windows, hardware, memória, disco, inicialização, Defender e processos; cria relatório local.
- **Analisar arquivos:** lê metadados e calcula hashes dentro de limites de quantidade/tempo; não apaga duplicatas.
- **Relatório da bateria:** solicita ao Windows um relatório HTML local.
- **Atalhos:** abrem recursos nativos; qualquer alteração posterior é decisão da pessoa usuária.
- **Reiniciar PC:** agenda reinicialização somente após confirmação e oferece cancelamento do contador.

## Fora do escopo

Prumo não altera Registro, serviços, Defender, Firewall, Windows Update, tarefas agendadas, BCD, drivers, VRAM, plano de energia ou limites de CPU; não encerra processos para liberar RAM; não remove Prefetch, caches de navegador, Lixeira ou arquivos pessoais; não assume propriedade nem contorna ACLs; não baixa código, não se atualiza sozinho e não envia dados pela rede.

## Relatórios e privacidade

Relatórios e logs ficam localmente em Documentos\Prumo\Relatorios. Diagnósticos e auditorias podem incluir nome do computador, caminhos completos, nomes de arquivos, processos e informações do sistema. Revise e remova dados pessoais antes de compartilhar.

A limpeza automática de relatórios antigos é restrita a padrões de nomes definidos pelo Prumo e a arquivos com mais de 90 dias. Arquivos que não correspondem a esses padrões ficam fora dessa regra.

## Revisão do código

Antes de executar uma cópia de terceiros, confira src/Prumo.ps1, src/Prumo.Cleanup.psm1 e src/Launcher.cs. O executável inicia o script PowerShell ao lado dele; mantenha os arquivos do pacote juntos.
