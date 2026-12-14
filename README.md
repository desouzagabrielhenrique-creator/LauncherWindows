# Launcher Windows

Assistente portátil, em português, para configurar um Windows 11 já instalado. Extraia a pasta inteira e execute **Abrir.cmd** ou **LauncherWindows.exe**, quando presente. O executável é um inicializador e precisa dos arquivos PowerShell ao lado dele.

## Uso

1. Selecione desktop ou notebook e indique o uso principal. O aplicativo tenta detectar CPU, RAM, GPU e bateria na própria máquina.
2. Abra **Otimização** para marcar os itens na mesma tela, ou clique em **Marcar recomendações** para revisar uma seleção sugerida. A lista mostra o valor que será aplicado. Dê dois cliques em uma linha para personalizar o valor na aba de origem. Clique em **Executar selecionados** para rodar o lote. Se houver limpeza, o launcher mostra quantos arquivos encontrou e pede confirmação antes de alterar o sistema.
3. Use **Instalar apps** para instalar o catálogo ou um ID exato do WinGet. Em **Excluir apps**, pesquise e selecione os itens na tabela. Confira a origem e o estado antes de confirmar. A lista inclui programas desktop registrados no Windows e apps Store/MSIX do perfil em execução. Apps portáteis sem registro e pacotes de outros perfis podem não aparecer. Use o modo avançado para liberar os itens marcados como **Modo avançado** durante a sessão atual. A confirmação de remoção continua necessária. Pacotes não removíveis, componentes essenciais e dependências sem desinstalador continuam bloqueados. Remover um item em modo avançado pode impedir que outros apps abram. A reinstalação depende do pacote original.
4. Use **Desfazer ajustes** para restaurar configurações registradas pelo programa. A desinstalação de um aplicativo tem seu próprio fluxo e não faz parte da reversão. Use a aba **Instalar apps** para reinstalá-lo se necessário.

## Correções da v14

- A busca de aplicativos e as etapas longas da limpeza executam em segundo plano e mostram o progresso. Uma falha ao montar a prévia da limpeza permite que os outros ajustes do lote continuem.
- A limpeza compara o identificador do arquivo no disco, o tamanho e as datas antes de excluir. Um arquivo substituído no mesmo caminho ou modificado depois da prévia fica de fora. [Microsoft Learn — identidade de arquivo no Windows](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/ns-fileapi-by_handle_file_information)
- Energia dispensa uma cópia quando os temporizadores já têm os valores pedidos. Se o Windows gravar um temporizador antes de retornar erro, o launcher verifica o valor e tenta restaurá-lo.
- O inicializador procura o PowerShell nativo mesmo quando aberto por um processo de 32 bits. Atalhos exibem falhas no log e o botão DISM/SFC mantém uma execução de reparo por janela do launcher. [Microsoft Learn — redirecionamento de arquivos de 32 bits](https://learn.microsoft.com/en-us/windows/win32/winprog64/file-system-redirector)

## Correções da v13

- A fila de desinstalação reconfirma cada aplicativo antes de executar. Se a instalação mudar durante a fila, o launcher pula aquele item e continua.
- Desfazer preserva também valores intermediários restaurados manualmente. Um conflito retira de uma vez o histórico daquele ajuste.
- Ao voltar para uma opção de energia usada anteriormente, o launcher pode reativar a cópia registrada e voltar ao plano escolhido manualmente se você desfizer.
- Revisar recomendações preserva os valores personalizados. Use **Marcar recomendações** para preencher as sugestões. A janela se ajusta à área de trabalho disponível.
- Se uma etapa da política **avisar antes do download** falhar, o launcher tenta reverter as alterações dessa tentativa e informa pendências. A política usa os valores de notificação e atualização automática descritos pela Microsoft. [Documentação do Windows Update](https://learn.microsoft.com/en-us/windows/deployment/update/waas-wu-settings#configuring-automatic-updates-by-editing-the-registry)
- Históricos de reversão inválidos são preservados. Uma referência de RAM inválida pode ser substituída pela interface.

## Correções da v12

- **Desfazer ajustes** preserva valores alterados manualmente, retira da fila o histórico daquele ajuste e continua com os outros itens. O resumo informa o que foi preservado e quais falhas ainda permitem nova tentativa.
- Reaplicar a mesma opção de energia enquanto o plano do launcher está ativo reaproveita o plano e grava só os temporizadores que mudaram. Trocar a base substitui a cópia ativa do launcher e mantém o registro do plano anterior para a reversão.

## Correções da v11

- O lote registra falhas por etapa e executa os outros itens selecionados.
- Uma falha ao configurar energia restaura o plano anterior e remove a cópia incompleta, quando o Windows permite.
- Desfazer preserva ajustes que mudaram externamente e continua revertendo os demais.
- A troca de perfil atualiza a disponibilidade dos temporizadores na bateria.
- A desinstalação confere se a entrada e sua versão ainda correspondem à seleção. Nomes ambíguos são encaminhados para Apps instalados do Windows. O inventário é atualizado depois do lote.
- A limpeza usa o mesmo arquivo aberto para validar o caminho, o tamanho e as datas antes de excluir. Arquivos em uso, alterados ou redirecionados são ignorados.

## Ajustes disponíveis

A aba **Otimização** reúne plano de energia, tela, suspensão, Modo de Jogo, captura, aparência, ponteiro, Widgets, recentes, busca web, limpeza e políticas locais. A instalação e a remoção de apps, DISM/SFC, drivers e medição continuam em seus próprios fluxos.

- **Energia**, **Tela** e **Suspensão**. Planos de energia e tempos separados para tomada e bateria quando o perfil é notebook. Zero significa nunca. Na primeira alteração, o launcher cria um plano separado e registra o plano anterior.
- **Jogos**. Modo de Jogo e preferência de captura da Xbox Game Bar.
- **Visual**. Animações da barra de tarefas e transparência. Pode ser preciso sair da conta e entrar novamente.
- **Mouse**. Aceleração do ponteiro, com restauração dos valores originais.
- **Manutenção**. Windows Update, inicialização, armazenamento, otimização nativa de unidades, histórico de confiabilidade, Gerenciador de Tarefas e diagnóstico DirectX.
- **Gráficos**. Lista de GPUs detectadas, seletor de executável e atalho para a preferência gráfica por aplicativo do Windows. A escolha da GPU é feita na tela nativa.
- **Limpeza**. Analisa temporários do perfil e caches de shaders DirectX e NVIDIA. Temporários devem ter mais de sete dias, e shaders mais de um dia. A confirmação exclui apenas arquivos que estavam na prévia e não mudaram desde a análise. A ação é permanente e pode recriar shaders na próxima execução. Downloads, Lixeira e relatórios de falha ficam fora dessa limpeza.
- **Recuperação**. Abre a Proteção do Sistema para revisar o espaço e criar um ponto manual. Também permite iniciar DISM seguido de SFC com confirmação, em uma janela separada. Use o reparo para falhas suspeitas de corrupção.
- **Interface**. Mostra ou oculta o botão Widgets e arquivos recentes. O controle dos resultados web usa a política documentada pela Microsoft e só aparece habilitado nas edições compatíveis. Windows 11 Pro tem atalho para Permissões de pesquisa. Alterações podem exigir novo login.
- **Drivers**. Identifica o hardware e abre páginas oficiais do fabricante sem procurar driver pela versão tipada nem executar instaladores no automático.
- **Medição**. Salva uma referência local de RAM em uso e disponível, com data e tempo ligado. Usa a leitura de memória física do Windows (a estimativa pode diferir do Gerenciador de Tarefas). A comparação não altera a compressão de memória nem mede FPS.
- **Políticas**. Opções individuais para Widgets, destaques da Pesquisa, recomendações do Explorador, Edge, compartilhamento P2P de atualizações, dados de diagnóstico, publicação de atividades e compatibilidade. O launcher grava os valores de política documentados no Registro, sem editar o arquivo local `Registry.pol`. Por isso, o Editor de Política de Grupo pode mostrar a entrada como não configurada, e políticas de domínio ou gerenciamento podem sobrescrever os valores. As opções aparecem com a edição compatível e exigem confirmação na execução em lote. Algumas afetam todos os usuários. Use **Desfazer ajustes** para reverter os valores registrados.
- **Pós-instalação**. Preferências tiradas do autounattend que podem ser escolhidas depois da instalação: inicialização rápida, extensões, arquivos ocultos e o comando Finalizar tarefa. A aba inclui compressão de memória como escolha reversível; deixe ligada em caso de dúvida. Em **Excluir apps**, o filtro do autounattend mostra os pacotes identificados que estão instalados neste perfil. Filtrar não desinstala nada.
- **Opções avançadas**. Windows Update pode avisar antes de baixar, com a atualização automática mantida habilitada. Desativar o mecanismo de compatibilidade ou relatórios de falha pode afetar jogos antigos e o diagnóstico de travamentos. Esses itens nunca entram nas recomendações automáticas.
- **Sensores**. Esta política aparece exclusivamente no perfil Desktop. Trocar para Notebook remove a opção e desmarca qualquer seleção pendente. O launcher também verifica o perfil antes de gravar. Se alguém já aplicou a política anteriormente no perfil Desktop, pode usar **Desfazer ajustes** para reverter.
- **Tutoriais**. Mapa de cobertura e preset de jogos. O preset marca energia, tela, suspensão e Modo de Jogo para revisão, sem aplicar nada ao clicar. Captura, mouse, visual e aplicativos continuam a critério do usuário.

A interface quebra textos longos em mais linhas e oferece rolagem em janelas menores. Nas listas, passe o mouse sobre uma linha para ler as colunas completas ou dê um clique duplo para abrir os detalhes. O aplicativo não aplica configurações ao abrir. O registro de reversão fica em `%LOCALAPPDATA%\LauncherWindows\undo.json`. Mantenha esse arquivo enquanto quiser reverter as mudanças. Instalação e remoção desktop usam o WinGet. A remoção de apps Store/MSIX usa o comando nativo do Windows apenas para o perfil em execução. Abra o launcher com a própria conta administrativa para inventariar os apps dela. O executável requer elevação pelo UAC. Se já estiver em uma sessão elevada ou houver uma política de UAC diferente, o Windows pode dispensar a pergunta visual. Algumas máquinas ou políticas podem limitar planos de energia. Se o Windows bloquear uma operação, o painel inferior informa o erro.

## Código e compilação

A interface e os ajustes foram escritos em **Windows PowerShell 5.1 + WinForms** para funcionar sem SDK adicional depois da formatação. PowerShell é adequado para operações nativas como `powercfg`, preferências do usuário e WinGet. O pequeno inicializador opcional em **C#** abre a interface sem console e exibe erros de inicialização. A marca foi criada com o ImageGen. Os arquivos `LauncherWindows.png` e `LauncherWindows.ico` ficam ao lado dos scripts. O executável incorpora o ICO; a janela também o carrega para a barra de tarefas. Para recriar o ICO a partir do PNG, execute `GerarIcone.ps1` com Windows PowerShell.

Prompt da marca usado no ImageGen: Use case: logo-brand. Original Windows desktop utility app icon for Launcher Windows, readable in taskbar at 16 px. Square centered chunky electric-blue rounded tile with deep navy-to-cobalt subtle gradient. One single bold white upward chevron cut diagonally like an abstract lightning bolt, above a tiny thick cyan baseline suggesting launch. Very simple geometry with thick strokes, no text or letters, no shadow outside the tile. True transparent alpha outside tile, about 7% empty padding on every edge. Crisp, high contrast, flat graphic with minimal depth. Do not resemble Microsoft's Windows logo.

Execute **Compilar.cmd** para gerar `LauncherWindows.exe` com o compilador .NET Framework. Se o compilador não estiver disponível, use **Abrir.cmd**. Para publicar no GitHub, mantenha os fontes no repositório e use a seção Releases para distribuir o ZIP. O executável gerado não é assinado. Se o Windows marcar os scripts como vindos da internet, revise o código antes de desbloquear o ZIP nas propriedades e extrair novamente.

Teste rápido da interface, sem aplicar configurações:

```powershell
powershell.exe -NoProfile -STA -ExecutionPolicy RemoteSigned -File .\Launcher.ps1 -SmokeTest
```

## Referências e cobertura

O XML do usuário foi consultado como referência. O launcher não incorpora o arquivo original, não executa seus scripts e não altera a ISO, outros perfis ou a configuração de segurança da instalação. Criptografia, proteção baseada em virtualização e componentes de autenticação foram mantidos fora do catálogo de otimizações.
 
Foram disponibilizadas oito transcrições completas e uma amostra de comentários. O nono vídeo foi conferido por amostragem visual do MP4, com trechos de transcrição indexados. O vídeo mostra antes/depois da RAM em repouso depois de vários ajustes. A medição não isola a compressão de memória. Trechos de formatação e instalação do sistema ficam fora do escopo.
 
- [TecnoArt — preferência gráfica por jogo, a partir de 9:38](https://www.youtube.com/watch?v=TU9uGbltY-s&t=578s) motivou a aba Gráficos. A limpeza com prévia reaproveita a ideia de revisar categorias no trecho a partir de 5:20.
- [TecnoArt — ponto de restauração, a partir de 1:43](https://www.youtube.com/watch?v=ojw5jmPK5Qg&t=103s) e [discussão sobre restauração e espaço](https://www.youtube.com/watch?v=Y4huySg_fDA&lc=UgwIrqFV9O51AaPrdPF4AaABAg) motivaram o atalho da Proteção do Sistema.
- [Discussão sobre reparo sem formatar](https://www.youtube.com/watch?v=dDBsKolGp2w&lc=UgwWPQFuuuSfIYTZ33x4AaABAg) motivou o botão de reparo. A sequência DISM → SFC segue a [documentação da Microsoft](https://support.microsoft.com/en-us/windows/experience/backup-recovery/using-system-file-checker-in-windows).
- [Relato de SSD a 100%](https://www.youtube.com/watch?v=TU9uGbltY-s&lc=Ugx8QJjzdQemxl4eNDR4AaABAg) não apresentou uma causa ou correção confirmada nas respostas consultadas. O launcher oferece ferramentas de diagnóstico para esse cenário.

- [Capítulos indexados de MwuhPwQb0QU](https://videohighlight.com/v/MwuhPwQb0QU?view=defaultSummary)
- [Transcrição indexada de kQM-iv7TQz0](https://summarizeyou.com/video-39297-so-consigo-usar-o-windows-11-assim-instalando-e-otimizando-o-windows)
- [Microsoft Learn — aceleração do mouse (SystemParametersInfo)](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-systemparametersinfow)
- [Resultado e comparação de RAM no vídeo do ET](https://www.youtube.com/watch?v=kQM-iv7TQz0&t=2248s)
- [Microsoft Learn — políticas da Pesquisa do Windows](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-search#donotusewebresults)
- [Microsoft Learn — arquivo recente e Start_TrackDocs](https://learn.microsoft.com/en-us/windows/apps/develop/settings/settings-common#personalization---start---show-recommended-apps)
- [Microsoft Learn — políticas de sensores](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-admx-sensors#disablesensors_2)
- [Microsoft Learn — Widgets](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-newsandinterests#allownewsandinterests)
- [Microsoft Learn — destaques da Pesquisa](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-search#allowsearchhighlights)
- [Microsoft Learn — Experiência do Windows](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-experience)
- [Microsoft Learn — Explorador de Arquivos](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-fileexplorer#disablegraphrecentitems)
- [Microsoft Learn — inicialização rápida do Edge](https://learn.microsoft.com/deployedge/microsoft-edge-browser-policies/startupboostenabled)
- [Microsoft Learn — Edge em segundo plano](https://learn.microsoft.com/deployedge/microsoft-edge-browser-policies/backgroundmodeenabled)
- [Microsoft Learn — Otimização de Entrega](https://learn.microsoft.com/windows/deployment/do/waas-delivery-optimization-reference)
- [Microsoft Learn — dados de diagnóstico](https://learn.microsoft.com/windows/privacy/configure-windows-diagnostic-data-in-your-organization)
- [Microsoft Learn — políticas de privacidade](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-privacy)
- [Microsoft Learn — compatibilidade de apps](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-admx-appcompat)
- [Microsoft Learn — opções do Windows Update](https://learn.microsoft.com/windows/deployment/update/waas-wu-settings)
- [Microsoft Learn — Windows Error Reporting](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-errorreporting#disablewindowserrorreporting)
- [Microsoft Learn — MMAgent](https://learn.microsoft.com/powershell/module/mmagent/disable-mmagent)
- [Microsoft Learn — powercfg](https://learn.microsoft.com/windows-hardware/design/device-experiences/powercfg-command-line-options)
- [Microsoft Learn — WinGet install](https://learn.microsoft.com/windows/package-manager/winget/install)
- [Microsoft Learn — WinGet uninstall](https://learn.microsoft.com/windows/package-manager/winget/uninstall)
- [Microsoft Learn — Aplicativos do Windows e da Store](https://learn.microsoft.com/windows-client/shell-experience/modern-inbox-store-apps-troubleshooting-guidance)
- [Microsoft Learn — Manifesto do aplicativo e UAC](https://learn.microsoft.com/windows/win32/secbp/running-with-administrator-privileges)

Links enviados, com duplicatas consolidadas:

- [TU9uGbltY-s](https://www.youtube.com/watch?v=TU9uGbltY-s)
- [ojw5jmPK5Qg](https://www.youtube.com/watch?v=ojw5jmPK5Qg)
- [UMIe33K2yng](https://www.youtube.com/watch?v=UMIe33K2yng)
- [dDBsKolGp2w](https://www.youtube.com/watch?v=dDBsKolGp2w)
- [zWHm-tLz3PU](https://www.youtube.com/watch?v=zWHm-tLz3PU)
- [MwuhPwQb0QU](https://www.youtube.com/watch?v=MwuhPwQb0QU)
- [150oITNRC1w](https://www.youtube.com/watch?v=150oITNRC1w)
- [kQM-iv7TQz0](https://www.youtube.com/watch?v=kQM-iv7TQz0)
- [Y4huySg_fDA](https://www.youtube.com/watch?v=Y4huySg_fDA)

