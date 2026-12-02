# Arquitetura do Prumo

Prumo é um aplicativo Windows Forms pequeno que usa um script PowerShell local para executar as tarefas de manutenção.

## Componentes

### `src/Launcher.cs`

- Constrói a interface Windows Forms.
- Apresenta as ações disponíveis e os atalhos do Windows.
- Inicia o Windows PowerShell 5.1 como processo filho, sem abrir uma janela de console.
- Lê stdout e stderr de forma assíncrona e mostra as mensagens no painel de atividade.
- Permite cancelar uma tarefa em execução e solicitar uma reinicialização com confirmação.

### `src/Prumo.ps1`

Contém as rotinas `Overview`, `Cleanup`, `Audit` e `Battery`.

- Usa CIM/WMI e cmdlets do Windows para coletar informações locais.
- Faz a limpeza limitada de arquivos temporários antigos.
- Procura arquivos grandes e calcula SHA-256 em uma amostra limitada de candidatos com o mesmo tamanho.
- Solicita ao `powercfg.exe` o relatório HTML de bateria.
- Registra mensagens e resultados em `Documentos\Prumo\Relatorios`.

### `src/app.manifest`

Declara `asInvoker`, de modo que o processo é executado com o nível de permissões da conta atual.

### `build.ps1`

Usa `Microsoft.CSharp.CSharpCodeProvider` e as assemblies do .NET Framework para compilar a interface. Copia o script e os arquivos auxiliares para `dist/Prumo`.

## Fluxo de execução

1. O usuário abre `Prumo.exe`.
2. A interface inicia uma ação do script local passando o nome da ação.
3. O PowerShell executa a rotina selecionada.
4. As mensagens são mostradas na interface e registradas em LOG.
5. Os relatórios específicos são gravados em TXT, CSV ou HTML.

A interface e o script são mantidos separados para que as rotinas possam ser revisadas sem vasculhar o código da janela.

## Decisões intencionais

- Sem dependências de Python, Node.js ou pacotes externos no runtime.
- Sem telemetria ou chamadas de rede.
- Sem privilégios administrativos automáticos.
- A auditoria é somente leitura.
- A limpeza tem escopo fixo e confirmação explícita.
