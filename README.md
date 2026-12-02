# Prumo

**Manutenção do Windows, com critério.**

Prumo é um utilitário gratuito e de código aberto para tarefas simples de manutenção no Windows. Ele reúne uma limpeza conservadora de temporários, uma auditoria de arquivos e alguns atalhos úteis do próprio Windows.

Não promete aumentar FPS, “liberar toda a RAM” ou acelerar o computador por mágica. A ideia é mostrar o que está acontecendo, fazer apenas o que é previsível e deixar a decisão com quem usa o PC.

## O que ele faz

- **Visão geral:** mostra versão do Windows, processador, memória, tempo ligado, espaço livre, plano de energia e, quando disponível, estado reportado das unidades.
- **Limpeza segura:** remove arquivos com mais de sete dias das pastas TEMP do usuário e do Windows. Arquivos ocupados ou sem permissão são ignorados.
- **Análise de arquivos:** procura arquivos com 50 MB ou mais em Downloads, Área de Trabalho, Documentos, Vídeos e Imagens. Compara hashes SHA-256 de grupos de mesmo tamanho para confirmar duplicatas dentro de um limite de análise.
- **Relatório da bateria:** pede ao Windows um relatório HTML, quando o equipamento fornece esses dados.
- **Atalhos:** abre Gerenciador de Tarefas, aplicativos de inicialização, configurações de armazenamento, Lixeira, Windows Update e Segurança do Windows. Também abre a pasta de relatórios e a pasta TEMP para consulta manual.
- **Relatórios locais:** grava logs e resultados em `Documentos\Prumo\Relatorios` e remove relatórios próprios com mais de 90 dias.

A análise de arquivos tem limite de 20.000 itens ou 45 segundos. Quando o limite é atingido, o relatório informa que a varredura ficou parcial. A auditoria não exclui nada. Relatórios e logs do próprio Prumo com mais de 90 dias são removidos para a pasta não crescer indefinidamente.

## O que ele não faz

Prumo não desativa serviços, não altera o Registro, não encerra processos, não mexe em Prefetch, não limpa caches de navegador, não apaga downloads ou arquivos pessoais e não cria tarefas agendadas. Também não tenta forçar a liberação de memória: o Windows administra isso sozinho.

A limpeza de temporários é a única rotina que remove arquivos. Ela pede confirmação e usa uma regra de idade de sete dias. A reinicialização, quando solicitada pela interface, também pede confirmação e inicia uma contagem de 60 segundos que pode ser cancelada.

## Requisitos

- Windows 10 ou Windows 11.
- Windows PowerShell 5.1.
- .NET Framework disponível no Windows (usado para compilar a interface).
- Conta comum do Windows. O Prumo não solicita elevação administrativa por padrão.

Não é necessário instalar Python, Node.js, Java ou baixar dependências.

## Instalação e uso

### Criar o executável

1. Baixe o código-fonte pelo botão **Code → Download ZIP** ou clone este repositório.
2. Extraia a pasta.
3. Execute `Build-Prumo.bat`.
4. O construtor compila `Prumo.exe`, copia o arquivo de manutenção ao lado dele e instala a pasta portátil em `Documentos\Prumo`.

Também é possível abrir o Windows PowerShell 5.1 na pasta do projeto e executar:

```powershell
.\build.ps1 -InstallToDocuments
```

Para apenas gerar a versão portátil dentro de `dist\Prumo`, sem copiar para Documentos:

```powershell
.\build.ps1
```

Mantenha `Prumo.exe` e `Prumo.ps1` juntos. O executável inicia o script local que acompanha o projeto. O manifesto declara nível de execução `asInvoker`: o programa não pede elevação administrativa.

### Executar

Abra `Documentos\Prumo\Prumo.exe`. A tela mostra quatro ações principais e atalhos do Windows. As tarefas aparecem no painel **Atividade**. Os arquivos gerados ficam em `Documentos\Prumo\Relatorios`.

## Privacidade

Prumo trabalha localmente. Não envia arquivos, relatórios, nomes de processos ou dados do computador para servidores. Não possui atualizador automático nem telemetria. Os relatórios podem conter caminhos pessoais do Windows; revise-os antes de publicar ou enviar a alguém.

## Código e compilação

A interface está em `src/Launcher.cs`. As tarefas de manutenção ficam em `src/Prumo.ps1`. `build.ps1` compila a interface com o compilador .NET Framework disponível no Windows PowerShell 5.1 e monta a pasta portátil.

O GitHub Actions também compila o projeto em um runner Windows e publica a pasta como artefato da execução. O projeto não inclui executável pré-compilado no repositório.

## Limitações conhecidas

- O estado de saúde da unidade depende do que o Windows e o driver disponibilizam. A ausência dessa informação não significa defeito.
- O relatório de bateria pode não ser gerado em computadores sem bateria ou sem dados expostos pelo firmware.
- A análise de arquivos é limitada por tempo e quantidade. Um resultado parcial não representa o disco inteiro.
- A quantidade de espaço liberado varia. Em algumas execuções, poucos ou nenhum temporário antigo estarão disponíveis.
- O executável é compilado localmente e não possui assinatura digital. O Windows ou um antivírus pode exibir um aviso de editor desconhecido.

## Licença

Distribuído sob a licença MIT. Consulte [LICENSE](LICENSE).
