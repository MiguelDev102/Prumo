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
- [x] Cenários de arquivo bloqueado, ACL de exclusão/listagem, falha de enumeração, atributos especiais, prévia adulterada/expirada e junction testados.
- [x] README, Guia, Changelog, política de segurança e resultado dos testes atualizados.
- [x] Tooltips explicam finalidade, alterações, riscos e limites das ações.
- [x] Build local recompilado com metadados 2.0.0.0; ZIP portátil criado.
- [x] 10 hashes SHA-256 conferidos sem divergência.
- [x] Workflow do GitHub Actions atualizado para validar sintaxe, executar testes, compilar e conferir pacote/hashes.
- [x] GitHub Actions aprovado no PR #1: sintaxe, testes, build, hashes e upload do artefato concluídos com sucesso.
- [ ] Validar visualmente a janela e os diálogos com cliques em uma sessão real.
- [ ] Repetir a validação em outra conta/instalação Windows 10/11.

## Git e publicação
- [x] Repositório de destino confirmado: MiguelDev102/Prumo.
- [x] Branch release/v2.0.0 criada a partir do HEAD da main pública, preservando o histórico.
- [x] Commit 34881e3 enviado; branch local sincronizada e sem alterações pendentes.
- [x] PR #1 aberto em modo rascunho, direcionado para main.
- [x] Revisão dos arquivos rastreados: sem executáveis, ZIPs, backups, relatórios locais ou credenciais.
- [ ] Conferir visualmente a interface e concluir a revisão do PR.
- [ ] Converter o PR em pronto para revisão e mesclar na main após aprovação.
- [ ] Criar a tag remota v2.0.0 após o merge.
- [ ] Criar a GitHub Release e anexar o ZIP portátil e SHA256SUMS.txt.

## Estado desta etapa

A versão 2.0.0 está enviada ao GitHub em uma branch separada e o PR #1 está aberto como rascunho. O GitHub Actions passou e publicou um artefato temporário de build (retenção de 14 dias). A main não foi alterada, e ainda não existe tag ou GitHub Release oficial. A validação visual manual e o teste em outra instalação continuam pendentes.
