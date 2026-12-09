# Prumo

**Manutenção do Windows, com critério.**

Prumo é uma ferramenta local para diagnóstico, auditoria de arquivos e limpeza conservadora de temporários. A versão 2.0 prioriza transparência: mostra o que será analisado, explica limites e riscos e evita alterações ocultas no sistema.

## Recursos

| Recurso | O que faz | Altera arquivos? |
|---|---|---:|
| Visão geral | Consulta Windows, CPU, memória, disco, inicialização, Defender, unidades físicas e processos com maior uso de RAM. | Não |
| Limpeza segura | Faz uma prévia e, após confirmação separada, remove arquivos elegíveis da TEMP local. | Sim, somente após confirmação |
| Analisar arquivos | Procura arquivos grandes e duplicatas exatas em pastas pessoais, com limites de tempo e quantidade. | Não |
| Relatório da bateria | Solicita ao Windows um relatório HTML de bateria. | Cria um relatório |

## Capturas de tela

**Janela principal**

![Janela principal do Prumo 2.0.0](docs/screenshots/prumo-v2-main.png)

*Saída da atividade local ocultada na captura para proteger caminhos e informações do computador.*

**Revisão da limpeza**

![Prévia de limpeza do Prumo 2.0.0](docs/screenshots/prumo-v2-cleanup-preview.png)

*Exemplo da etapa de revisão antes da confirmação. Os nomes dos temporários locais foram ocultados. A captura não confirma nem executa a exclusão; quantidade e espaço estimado variam conforme o computador.*

## Regras da limpeza

A limpeza considera somente arquivos diretamente dentro de %LOCALAPPDATA%\Temp, com data de modificação superior a sete dias. Não percorre subpastas nem inclui %WINDIR%\Temp, Downloads, Documentos, Área de Trabalho, vídeos, imagens, Prefetch, caches de navegador ou Lixeira.

Somente arquivos com atributo exatamente Archive ou Normal podem entrar na prévia. Arquivos com atributos combinados, ocultos, de sistema, somente leitura, temporários especiais, compactados, criptografados, offline/nuvem, links ou bits desconhecidos ficam fora. Arquivos bloqueados, sem permissão, alterados depois da prévia ou que desapareceram são ignorados.

O fluxo tem duas etapas: a prévia apresenta quantidade, espaço estimado e primeiros nomes; uma segunda janela pede confirmação. A prévia expira após dez minutos e é de uso único. Cada item é revalidado antes da exclusão.

## Instalação

1. Extraia Prumo-v2.0.0-windows.zip.
2. Mantenha Prumo.exe, Prumo.ps1 e Prumo.Cleanup.psm1 juntos na mesma pasta.
3. Execute Prumo.exe. Não há elevação UAC automática.
4. Leia GUIA.md antes de usar a limpeza ou reinicialização.

Requer Windows 10/11 e Windows PowerShell 5.1. Não exige internet durante o uso.

## Relatórios e privacidade

Relatórios e logs ficam em Documentos\Prumo\Relatorios. Relatórios de auditoria podem conter nomes de processos e caminhos completos; revise antes de compartilhar.

A prévia pendente fica temporariamente em %LOCALAPPDATA%\Prumo\PendingCleanup, é de uso único e é removida após execução ou cancelamento. Prumo não envia dados, não tem telemetria, não baixa módulos e não se atualiza sozinho.

## Segurança

Prumo não modifica Registro, serviços, Defender, Firewall, Windows Update, tarefas agendadas, BCD, plano de energia ou limites de CPU. Não encerra processos para "liberar RAM", não apaga Prefetch e não tenta remover arquivos bloqueados à força.

Nenhum critério de idade prova que um temporário deixou de ser necessário ao aplicativo que o criou. A limpeza exige revisão humana. Consulte docs/SEGURANCA.md e GUIA.md.

## Desenvolvimento e testes

- Código-fonte: src/
- Teste comportamental: tests/Test-Cleanup.ps1 (última execução: 31 aprovados, 0 falhas, 1 cenário ignorado por restrição de symlink nesta conta).
- Build: build.ps1 (Windows PowerShell 5.1)

Execute sem privilégios administrativos:

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Test-Cleanup.ps1

Consulte CHANGELOG.md, GUIA.md, docs/SEGURANCA.md e tests/RESULTADO-TESTES.md.

## Licença

MIT. Consulte LICENSE.
