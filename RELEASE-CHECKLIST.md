# Checklist de publicação — Prumo 2.0.0

## Código e segurança
- [x] Interface WinForms e lógica PowerShell separadas.
- [x] Módulo de limpeza separado e passível de teste isolado.
- [x] Limpeza limitada à TEMP local da conta, somente primeiro nível e arquivos com mais de sete dias.
- [x] Lista permitida de atributos: somente Archive ou Normal; demais estados ficam fora.
- [x] Prévia, confirmação explícita, expiração em dez minutos e uso único.
- [x] Revalidação de raiz, caminho, atributos, tamanho, idade e data antes da tentativa de remoção.
- [x] Arquivos bloqueados, sem permissões, alterados ou ausentes são ignorados e registrados.
- [x] Proteção contra prévia adulterada que tente sair da raiz autorizada.
- [x] Sem elevação automática ou alterações ocultas em configurações do Windows.

## Testes, interface e pacote
- [x] Bateria comportamental em pastas descartáveis: 31 aprovados, 0 falhas, 1 cenário ignorado.
- [x] Repetição dos testes na cópia de preparação da branch release/v2.0.0.
- [x] Testes comportamentais também executados no runner Windows isolado do GitHub Actions.
- [x] Cenários de arquivo bloqueado, ACL de exclusão/listagem, falha de enumeração, atributos especiais, prévia adulterada/expirada e junction testados.
- [x] README, Guia, Changelog, política de segurança e resultado dos testes atualizados.
- [x] Tooltips explicam finalidade, alterações, riscos e limites das ações.
- [x] Janela principal e diálogo de prévia validados visualmente com o aplicativo real aberto.
- [x] Capturas reais incluídas no README; caminhos, logs e nomes de arquivos locais ocultados por privacidade.
- [x] As duas capturas também são copiadas para o pacote portátil para manter os links do README funcionais.
- [x] Build local com metadados 2.0.0.0; ZIP portátil com 13 entradas.
- [x] 12 hashes SHA-256 conferidos sem divergência.
- [x] Workflow do GitHub Actions verifica sintaxe, executa testes, compila, confere 12 hashes e as 2 imagens no ZIP.
- [x] GitHub Actions #8 aprovado no commit final da branch release/v2.0.0.
- [ ] Teste manual completo em outra instalação Windows 10/11 (o CI executa testes automatizados, não substitui essa validação visual).

## Git e publicação
- [x] Repositório de destino confirmado: MiguelDev102/Prumo.
- [x] Branch release/v2.0.0 criada a partir do HEAD da main pública, preservando o histórico.
- [x] Revisão dos arquivos rastreados: sem executáveis, ZIPs, backups, relatórios locais ou credenciais.
- [x] PR #1 mesclado na main, preservando os quatro commits da atualização.
- [x] Merge commit: ba7033ff6df3489abe3b32f5fe74ad80717fca03.
- [x] Tag anotada v2.0.0 criada e enviada ao GitHub.
- [x] GitHub Release v2.0.0 publicada com o ZIP portátil, SHA256SUMS.txt e checksum do ZIP.
- [x] Descrição e tópicos do repositório atualizados.

## Estado final

A versão 2.0.0 foi publicada em https://github.com/MiguelDev102/Prumo/releases/tag/v2.0.0.

O GitHub Actions passou em todas as etapas; as capturas reais foram adicionadas ao README e incluídas no pacote portátil com dados locais ocultados. A única validação ainda recomendada é um teste manual em outra instalação Windows 10/11.
