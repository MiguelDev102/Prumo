# Guia de uso do Prumo 2.0

Este guia descreve o que cada botão faz, como usar, o que pode mudar e os riscos.

## Antes de começar

- Execute o Prumo normalmente, sem "Executar como administrador".
- O relatório de memória é uma fotografia do momento, não uma medição permanente.
- Os resultados são diagnósticos, não promessa de aumento de FPS.
- Relatórios ficam em Documentos\Prumo\Relatorios e podem conter caminhos completos, nomes de arquivos e processos. Revise antes de compartilhar.

## 1. Visão geral

**O que faz:** consulta Windows, modelo do computador, processador, RAM, tempo ligado, disco do sistema, plano de energia, inicialização, Defender, unidades físicas quando disponíveis e processos com maior uso de memória.

**Como usar:** clique em Visão geral e aguarde. Abra Relatórios para consultar o diagnóstico e o log.

**O que altera:** nada nas configurações; apenas cria relatório e log locais.

**Risco/limites:** baixo. Os dados variam ao longo do uso; alguns campos podem não estar disponíveis. O Prumo não encerra processos nem tenta esvaziar RAM à força.

## 2. Limpeza segura

**O que faz:** procura arquivos comuns antigos diretamente na pasta TEMP local da conta. Idade mínima: sete dias.

**Como usar:**
1. Clique em Limpeza segura. A primeira etapa é somente uma prévia.
2. Leia quantidade, espaço estimado, itens protegidos e os primeiros nomes.
3. Na janela de revisão, escolha Sim somente se concordar. Não cancela sem excluir.
4. A execução revalida cada arquivo. Consulte o relatório para ver removidos e ignorados.

**O que pode ser removido:** somente arquivos diretamente em %LOCALAPPDATA%\Temp com mais de sete dias e atributo exatamente Archive ou Normal. Qualquer combinação, atributo especial ou bit desconhecido fica fora.

**O que fica fora:** subpastas, %WINDIR%\Temp, Downloads, Documentos, Área de Trabalho, vídeos, imagens, Prefetch, caches de navegador e Lixeira. Também ficam fora arquivos ocultos, de sistema, somente leitura, Temporary, compactados, criptografados, offline/de nuvem, links/reparse points, atributos combinados e bits desconhecidos.

**Riscos:** um arquivo antigo em TEMP ainda pode ser necessário a um aplicativo. Feche programas que estejam instalando, atualizando ou exportando arquivos antes de confirmar. Arquivos bloqueados, sem permissão ou modificados depois da prévia são ignorados. Não tente contornar isso executando o Prumo como administrador.

**Validade:** a prévia expira em dez minutos e só pode ser usada uma vez. Ao cancelar, ela é descartada. Se os dados estiverem inválidos ou a janela de confirmação não aparecer, nenhum arquivo deve ser excluído.

## 3. Analisar arquivos

**O que faz:** examina Downloads, Área de Trabalho, Documentos, Vídeos e Imagens à procura de arquivos de 50 MB ou mais. Calcula SHA-256 em grupos de mesmo tamanho para confirmar duplicatas exatas, com orçamento limitado.

**Como usar:** clique em Analisar arquivos e consulte o relatório, o CSV de arquivos grandes e o CSV de duplicatas, quando gerados.

**O que altera:** nada nos arquivos. Lê metadados e conteúdo para os hashes.

**Riscos/limites:** pode consumir disco/CPU durante os hashes. Para após 20.000 arquivos ou 45 segundos e pode gerar resultado parcial. O hash tem orçamento de até 50 arquivos. Duplicatas não são apagadas automaticamente; confira os caminhos antes de qualquer ação manual.

## 4. Relatório da bateria

**O que faz:** pede ao Windows um relatório HTML de bateria.

**Como usar:** clique em Relatório da bateria e abra o arquivo gerado em Relatórios.

**O que altera:** cria um relatório; não muda plano de energia ou configurações.

**Risco/limites:** baixo. Pode não gerar dados em computadores sem bateria ou sem informações de firmware.

## Atalhos do Windows

- **Gerenciador de Tarefas:** abre o Gerenciador; encerre processos apenas quando souber o que são.
- **Inicialização:** abre aplicativos de inicialização; desabilitar algo pode impedir um programa de iniciar automaticamente.
- **Armazenamento:** abre configurações de armazenamento; revise as opções antes de mudar algo.
- **Lixeira:** abre a Lixeira; o Prumo não a esvazia.
- **Windows Update:** abre atualizações; o Prumo não pausa nem desativa updates.
- **Segurança:** abre Segurança do Windows; o Prumo não desativa Defender.
- **Relatórios:** abre a pasta local de relatórios.
- **Guia de uso:** abre este documento, se estiver junto do executável.
- **Pasta TEMP:** abre a TEMP local para inspeção manual. Não apague arquivos desconhecidos só por estarem ali.

## Cancelar tarefa e reiniciar

**Cancelar tarefa:** interrompe a tarefa atual após confirmação. O relatório pode ficar incompleto. Não desfaz operações já concluídas.

**Reiniciar PC:** agenda reinicialização em 60 segundos, somente após confirmação. Salve seu trabalho antes. O botão muda para Cancelar reinício enquanto o contador está ativo; shutdown /a também pode cancelar. Reiniciar fecha aplicativos e pode causar perda de dados não salvos.

## O que o Prumo não faz

Não modifica Registro, serviços, Defender, Firewall, Windows Update, tarefas agendadas, BCD, drivers, VRAM ou plano de energia; não encerra processos para liberar RAM; não apaga Prefetch, caches, downloads, documentos, fotos, vídeos ou Lixeira; não contorna ACLs; não se conecta à internet nem transmite relatórios.

## Diagnóstico

- **A limpeza não encontra nada:** pode ser normal; só considera arquivos comuns na raiz TEMP com mais de sete dias.
- **Um arquivo foi ignorado:** pode estar aberto, bloqueado, sem permissão ou ter mudado após a prévia.
- **Auditoria parcial:** atingiu 20.000 arquivos ou 45 segundos; não é inventário completo.
- **Relatório não criado:** confira permissões em Documentos\Prumo\Relatorios e consulte o log.
- **Executável não abre:** mantenha Prumo.exe, Prumo.ps1 e Prumo.Cleanup.psm1 juntos. Não remova o módulo.
