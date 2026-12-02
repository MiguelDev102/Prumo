# Segurança e comportamento

Prumo foi projetado para rodar com as permissões da conta atual. O manifesto declara `asInvoker`: o aplicativo não solicita elevação administrativa automaticamente.

## Operações que alteram arquivos

A única rotina de manutenção que exclui arquivos é a limpeza de temporários. Ela pede confirmação na interface e considera apenas arquivos com mais de sete dias localizados em:

- `%TEMP%` da conta atual;
- `%WINDIR%\Temp`.

Arquivos em uso, bloqueados ou sem permissão são ignorados. Pastas de cache, Downloads, Documentos, Vídeos, imagens, Prefetch e a Lixeira não são alvos da rotina.

O programa também remove relatórios que ele próprio reconhece pelo nome e que tenham mais de 90 dias dentro de `Documentos\Prumo\Relatorios`. Outros arquivos nessa pasta não são abrangidos.

## Auditoria

A análise de arquivos é somente leitura. Ela procura arquivos de 50 MB ou mais em pastas do perfil do usuário e aplica limites de 20.000 arquivos ou 45 segundos. O resultado pode ser parcial.

A verificação SHA-256 é limitada a grupos de arquivos grandes com o mesmo tamanho e a um orçamento de até 50 arquivos analisados por hash. Portanto, a ausência de duplicatas no relatório não prova que não existam duplicatas no computador.

## Fora do escopo

Prumo não:

- altera o Registro ou serviços do Windows;
- desativa antivírus, Firewall, Windows Update ou tarefas agendadas;
- encerra processos para tentar liberar RAM;
- apaga Prefetch ou caches de navegador;
- limpa a Lixeira;
- muda plano de energia ou limites do processador;
- executa SFC, DISM ou CHKDSK automaticamente;
- cria tarefas agendadas;
- envia dados pela rede.

A reinicialização é uma ação separada, iniciada somente depois de confirmação explícita na interface. O Windows inicia uma contagem de 60 segundos e ela pode ser cancelada.

## Relatórios e privacidade

Todos os relatórios são gravados localmente em `Documentos\Prumo\Relatorios`. Relatórios de auditoria podem incluir caminhos completos de arquivos e nomes de processos. Revise-os antes de publicar ou compartilhar.

## Código-fonte

O executável inicia `Prumo.ps1`, que deve permanecer na mesma pasta. Para conferir o comportamento, leia `src/Prumo.ps1` e `src/Launcher.cs` antes de executar ou compilar uma versão obtida de terceiros.

Prumo não baixa código, não atualiza a si próprio e não requer conexão com a internet durante o uso.
