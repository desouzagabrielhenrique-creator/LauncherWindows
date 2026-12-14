$PolicyCatalog = @(
    @{Id='PolicyWidgets'; Name='Desativar painel de Widgets'; Family='Desktop'; Value=0; Path='HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; Entry='AllowNewsAndInterests'; Editions='Pro'; Effect='Oculta o painel de Widgets e sua entrada na barra para todos os usuários.'},
    @{Id='PolicySearchHighlights'; Name='Ocultar destaques da Pesquisa'; Family='Desktop'; Value=0; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Entry='EnableDynamicContentInWSB'; Editions='Pro'; Effect='Remove destaques temáticos da pesquisa. A busca local continua disponível.'},
    @{Id='PolicyExplorerGraph'; Name='Ocultar sugestões da conta no Explorador'; Family='Desktop'; Value=1; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'; Entry='DisableGraphRecentItems'; Editions='Pro'; Build=22621; Effect='A página Inicial do Explorador deixa de exibir destaques, recentes e favoritos baseados na conta.'},
    @{Id='PolicyEdgeBoost'; Name='Desativar inicialização rápida do Edge'; Family='Navegador'; Value=0; Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Entry='StartupBoostEnabled'; Editions='All'; Effect='Reduz processos carregados antes de abrir o Edge. A primeira abertura pode demorar mais.'},
    @{Id='PolicyEdgeBackground'; Name='Desativar Edge em segundo plano'; Family='Navegador'; Value=0; Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Entry='BackgroundModeEnabled'; Editions='All'; Effect='O Edge fecha processos de fundo depois da última janela. Algumas extensões deixam de funcionar com ele fechado.'},
    @{Id='PolicyDelivery'; Name='Desativar compartilhamento P2P de atualizações'; Family='Rede'; Value=0; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; Entry='DODownloadMode'; Editions='Pro'; Effect='Reduz upload para outros PCs. O Windows Update continua baixando por HTTP e pode usar mais internet em redes com vários PCs.'},
    @{Id='PolicyRequiredDiagnostics'; Name='Enviar apenas dados de diagnóstico obrigatórios'; Family='Privacidade'; Value=1; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Entry='AllowTelemetry'; Editions='Pro'; Effect='Limita os dados de diagnóstico do Windows ao nível obrigatório. O histórico local de falhas continua disponível.'},
    @{Id='PolicyActivityFeed'; Name='Desativar feed de atividades'; Family='Privacidade'; Value=0; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Entry='EnableActivityFeed'; Editions='Pro'; Effect='Desabilita o feed em versões e apps que ainda o usam. Pode reduzir integração entre experiências.'},
    @{Id='PolicyActivityPublish'; Name='Bloquear publicação de atividades'; Family='Privacidade'; Value=0; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Entry='PublishUserActivities'; Editions='Pro'; Effect='Apps e Windows perdem a capacidade de publicar atividades para retomar tarefas.'},
    @{Id='PolicyActivityUpload'; Name='Bloquear envio de atividades'; Family='Privacidade'; Value=0; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Entry='UploadUserActivities'; Editions='Pro'; Effect='Interrompe o envio de atividades publicadas. Não apaga o histórico existente.'},
    @{Id='PolicyCloudContent'; Name='Desativar conteúdo otimizado em nuvem'; Family='Desktop'; Value=1; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Entry='DisableCloudOptimizedContent'; Editions='Enterprise'; Effect='Algumas telas passam a mostrar conteúdo padrão. Exige uma edição compatível.'},
    @{Id='PolicyConsumerSuggestions'; Name='Desativar experiências de consumidor'; Family='Desktop'; Value=1; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Entry='DisableWindowsConsumerFeatures'; Editions='Enterprise'; Effect='Reduz algumas sugestões de apps e notificações da Microsoft. Exige uma edição compatível.'},
    @{Id='PolicyAppTelemetry'; Name='Desativar telemetria de compatibilidade de apps'; Family='Compatibilidade'; Value=0; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Entry='AITEnable'; Editions='Pro'; Effect='Reduz dados de compatibilidade enviados. Pode reduzir dados úteis sobre problemas de apps.'},
    @{Id='PolicyStepsRecorder'; Name='Desativar Gravador de Passos'; Family='Compatibilidade'; Value=1; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Entry='DisableUAR'; Editions='Pro'; Effect='Impede registrar passos de reprodução para suporte. Pode não ter efeito em builds onde a ferramenta já foi retirada.'},
    @{Id='PolicyCompatibilityAssistant'; Name='Desativar Assistente de Compatibilidade'; Family='Compatibilidade'; Value=1; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Entry='DisablePCA'; Editions='Pro'; Effect='Remove avisos e correções do assistente. Jogos e instaladores antigos podem precisar de ajuste manual.'},
    @{Id='PolicyWer'; Name='Desativar relatórios de falha (WER)'; Family='Diagnóstico'; Advanced=$true; Value=1; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Entry='Disabled'; Editions='Pro'; Effect='Deixa de coletar e enviar relatórios. Dificulta investigar falhas. Mantenha ativo se o PC trava ou reinicia.'},
    @{Id='PolicyCompatEngine'; Name='Desativar mecanismo de compatibilidade'; Family='Compatibilidade'; Advanced=$true; Value=1; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Entry='DisableEngine'; Editions='Pro'; Effect='Remove correções de compatibilidade do Windows. Jogos e instaladores antigos podem parar de abrir.'},
    @{Id='PolicyUpdateNotify'; Name='Windows Update: avisar antes do download'; Family='Atualizações'; Advanced=$true; Value=2; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Entry='AUOptions'; Editions='Pro'; Effect='O Windows continua procurando atualizações, mas pede intervenção antes do download. Pode atrasar correções se você ignorar os avisos.'},
    @{Id='PolicySensors'; Name='Desativar sensores'; Family='Hardware'; Value=1; Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors'; Entry='DisableSensors'; Editions='Pro'; DesktopOnly=$true; Effect='Programas perdem acesso a sensores, como luz ambiente ou orientação. É opcional mesmo no desktop.'}
)
foreach($policy in $PolicyCatalog){$RegistryOptions[$policy.Id]=@($policy.Path,$policy.Entry)}

function Get-PolicyState($Policy,[string]$Edition,[int]$Build,[bool]$Notebook) {
    if($Notebook -and $Policy.DesktopOnly){return 'Hidden'}
    $enterprise=$Edition -match '^(Enterprise|Education|IoTEnterprise)'
    $pro=$enterprise -or $Edition -match '^Professional'
    if(($Policy.Editions -eq 'Pro' -and !$pro) -or ($Policy.Editions -eq 'Enterprise' -and !$enterprise)){return 'Unsupported'}
    if($Policy.Build -and $Build -lt $Policy.Build){return 'Unsupported'}
    return 'Available'
}

function Set-OptimizationPolicy([string]$Id,[string]$Edition,[int]$Build,[bool]$Notebook) {
    $policy=$PolicyCatalog | Where-Object Id -EQ $Id | Select-Object -First 1
    if(!$policy -or (Get-PolicyState $policy $Edition $Build $Notebook) -ne 'Available'){
        throw 'Política indisponível para o perfil ou a edição selecionada.'
    }
    if($policy.Id -ne 'PolicyUpdateNotify'){
        Set-Preference $policy.Id $policy.Value
        return
    }
    $before=@(Read-Undo).Count
    try{
        Set-Preference $policy.Id $policy.Value
        Set-Preference 'AutoUpdateEnabled' 0
    }catch{
        $original=$_.Exception.Message
        $entries=New-Object 'System.Collections.Generic.List[object]'
        foreach($entry in (Read-Undo)){$entries.Add($entry)}
        $issues=@(for($i=$entries.Count-1;$i -ge $before;$i--){
            try{
                Undo-LauncherEntry $entries[$i]
                $entries.RemoveAt($i)
                Save-Undo -Entries ($entries.ToArray())
            }catch{$_.Exception.Message}
        })
        if($issues.Count){throw "$original A reversão do Windows Update ficou pendente. $($issues -join ' ')"}
        throw "$original As alterações desta tentativa foram revertidas."
    }
}

