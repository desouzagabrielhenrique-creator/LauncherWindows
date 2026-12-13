param([switch]$SmokeTest,[string]$PreviewPath,[string]$PreviewTab='Otimização')
. "$PSScriptRoot\Core.ps1"
. "$PSScriptRoot\Inventory.ps1"
. "$PSScriptRoot\Maintenance.ps1"
. "$PSScriptRoot\Diagnostics.ps1"
. "$PSScriptRoot\Layout.ps1"
. "$PSScriptRoot\Policies.ps1"
if (!$SmokeTest) {
    $principal=New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if (!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        $starter=Join-Path $PSScriptRoot 'LauncherWindows.exe'
        if (Test-Path -LiteralPath $starter) { Start-Process -FilePath $starter -Verb RunAs }
        else {
            $engine="$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
            $parameters='-NoProfile -STA -ExecutionPolicy RemoteSigned -File "' + $PSCommandPath + '"'
            Start-Process -FilePath $engine -Verb RunAs -ArgumentList $parameters
        }
        return
    }
}
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
if(!('LauncherWindows.ShellIdentity' -as [type])){
    Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
namespace LauncherWindows {
    public static class ShellIdentity {
        [DllImport("shell32.dll", CharSet=CharSet.Unicode)]
        public static extern int SetCurrentProcessExplicitAppUserModelID(string appId);
    }
}
'@
}
if(!$SmokeTest){$null=[LauncherWindows.ShellIdentity]::SetCurrentProcessExplicitAppUserModelID('LauncherWindows.PosFormatacao')}
$script:Journal=Join-Path $env:LOCALAPPDATA 'LauncherWindows\undo.json'
$mutex=New-Object Threading.Mutex($false,'Local\LauncherWindows-UI')
try {$owned=$mutex.WaitOne(0)} catch [Threading.AbandonedMutexException] {$owned=$true}
if (!$owned) {throw 'O launcher já está aberto.'}
$form=New-Object Windows.Forms.Form
$form.Text='Launcher Windows | Pós-formatação'
$appIcon=$null
$appLogo=$null
$iconPath=Join-Path $PSScriptRoot 'LauncherWindows.ico'
$logoPath=Join-Path $PSScriptRoot 'LauncherWindows.png'
if(Test-Path -LiteralPath $iconPath){
    $appIcon=New-Object Drawing.Icon($iconPath)
    $form.Icon=$appIcon
}
$form.ClientSize=New-Object Drawing.Size(1000,720)
$form.MinimumSize=New-Object Drawing.Size(780,585)
$form.StartPosition='CenterScreen'
$form.Font=New-Object Drawing.Font('Segoe UI',10)
$form.AutoScaleMode='Dpi'
$ink=[Drawing.Color]::FromArgb(35,48,68)
$brand=[Drawing.Color]::FromArgb(29,78,216)
$muted=[Drawing.Color]::FromArgb(76,90,111)
$form.BackColor=[Drawing.Color]::FromArgb(239,244,251)
$form.ForeColor=$ink
function Control($parent,$type,$text,$x,$y,$w,$h) {
    $c=New-Object "Windows.Forms.$type"
    if ($type -ne "NumericUpDown") {$c.Text=$text}; $c.SetBounds($x,$y,$w,$h); $parent.Controls.Add($c); $c
}
function Appearance($button,[bool]$primary) {
    $button.FlatStyle='Flat'
    $button.FlatAppearance.BorderColor=[Drawing.Color]::FromArgb(211,223,240)
    $button.BackColor=if($primary){$brand}else{[Drawing.Color]::White}
    $button.ForeColor=if($primary){[Drawing.Color]::White}else{$ink}
    $button.Cursor=[Windows.Forms.Cursors]::Hand
}
$header=Control $form Panel '' 0 0 1000 68
$header.Anchor='Top,Left,Right'
$header.BackColor=[Drawing.Color]::FromArgb(19,34,58)
if(Test-Path -LiteralPath $logoPath){
    $appLogo=[Drawing.Image]::FromFile($logoPath)
    $logoBox=Control $header PictureBox '' 18 11 47 47
    $logoBox.SizeMode='Zoom'
    $logoBox.Image=$appLogo
}
$title=Control $header Label 'Launcher Windows' 72 7 420 34
$title.Font=New-Object Drawing.Font('Segoe UI',18,[Drawing.FontStyle]::Bold)
$title.ForeColor=[Drawing.Color]::White
$tag=Control $header Label 'Configuração pós-formatação' 74 42 480 22
$tag.ForeColor=[Drawing.Color]::FromArgb(190,206,231)
$tabs=Control $form TabControl '' 14 83 972 496
$tabs.Anchor='Top,Bottom,Left,Right'
$tabs.DrawMode='OwnerDrawFixed'
$tabs.SizeMode='Normal'
$tabs.ItemSize=New-Object Drawing.Size(0,29)
$tabs.Padding=New-Object Drawing.Point(12,5)
$script:PageLayoutRunning=$false
$tabs.Multiline=$true
$tabs.Add_DrawItem({
    param($sender,$e)
    $selected=$e.Index -eq $sender.SelectedIndex
    $fill=if($selected){[Drawing.Color]::White}else{[Drawing.Color]::FromArgb(225,234,248)}
    $brush=New-Object Drawing.SolidBrush($fill)
    try{$e.Graphics.FillRectangle($brush,$e.Bounds)}finally{$brush.Dispose()}
    if($selected){
        $accent=New-Object Drawing.SolidBrush($brand)
        try{$e.Graphics.FillRectangle($accent,$e.Bounds.X,($e.Bounds.Bottom-3),$e.Bounds.Width,3)}finally{$accent.Dispose()}
    }
    $color=if($selected){$brand}else{$ink}
    [Windows.Forms.TextRenderer]::DrawText($e.Graphics,$sender.TabPages[$e.Index].Text,$sender.Font,$e.Bounds,$color,'HorizontalCenter,VerticalCenter,NoPrefix')
})
function Page($name,$heading,$desc) {
    $p=New-Object Windows.Forms.TabPage; $p.Text=$name; $p.AutoScroll=$true; $p.BackColor=[Drawing.Color]::White
    $tabs.TabPages.Add($p)
    $h=Control $p Label $heading 20 18 845 35
    $h.Font=New-Object Drawing.Font('Segoe UI',18,[Drawing.FontStyle]::Bold)
    $null=Control $p Label $desc 20 68 845 55
    $p
}
function Choice($p,$items,$x,$y) {
    $c=Control $p ComboBox '' $x $y 285 30
    $c.DropDownStyle='DropDownList'; $c.Items.AddRange([object[]]$items); $c.SelectedIndex=0; $c
}
function Check($p,$text,$y) { Control $p CheckBox $text 20 $y 820 32 }
function Info($p,$benefit,$risk) {
    $null=Control $p Label "Benefício: $benefit" 20 280 845 42
    $null=Control $p Label "Risco ou efeito: $risk" 20 325 845 54
    Control $p Label '' 20 388 845 48
}
$log=Control $form TextBox '' 14 631 972 74
$log.Multiline=$true; $log.ReadOnly=$true; $log.ScrollBars='Vertical'; $log.Anchor='Bottom,Left,Right'
function Note($text) { $log.AppendText("$(Get-Date -Format HH:mm:ss)  $text" + [Environment]::NewLine) }

$welcome=Page 'Bem-vindo' 'Como você usa esta máquina?' 'Escolha o tipo de máquina e o uso principal para preencher sugestões. Só as opções marcadas serão executadas.'
$null=Control $welcome Label 'Tipo de máquina' 20 122 250 24
$null=Control $welcome Label 'Uso principal' 330 122 260 24
$machine=Choice $welcome @('Desktop','Notebook') 20 152
$purpose=Choice $welcome @('Trabalho e estudo','Jogos','Uso misto','Economia de bateria') 330 152
function Hardware($class) { try { Get-CimInstance -ClassName $class -ErrorAction Stop } catch {} }
$sys=Hardware Win32_ComputerSystem
$cpu=Hardware Win32_Processor | Select-Object -First 1
$gpu=@(Hardware Win32_VideoController | Where-Object Name -NotMatch 'virtual|remote|basic display' | ForEach-Object Name)
$ram=if($sys){[int][math]::Round($sys.TotalPhysicalMemory/1GB)}else{0}
if(Hardware Win32_Battery){$machine.SelectedIndex=1}
$ramText=if($ram){"$ram GB"}else{'não detectada'}
$null=Control $welcome Label ("RAM: $ramText  |  CPU: $($cpu.Name)" + [Environment]::NewLine + "GPU: $($gpu -join ' / ')") 20 211 850 66
$review=Control $welcome Button 'Ver ajustes sugeridos' 20 295 225 36

$batch=Page 'Otimização' 'Otimização em lote' 'Marque o que quer aplicar. Use as sugestões para preencher a lista ou dê dois cliques em um item para ajustar os valores.'
$power=Page 'Energia' 'Plano de energia' 'O launcher cria uma cópia do plano e registra o anterior para reversão.'
$powerCheck=Check $power 'Aplicar o plano escolhido' 125
$plan=Choice $power @($Plans.Keys) 20 173
$powerHint=Info $power 'Ajusta o consumo e a resposta do sistema.' 'Alto desempenho e Desempenho Máximo podem aumentar consumo, calor e ruído. O ganho em jogo varia.'
function TimerPage($name,$heading,$benefit,$risk) {
    $p=Page $name $heading 'Informe minutos de inatividade. Use 0 para nunca.'
    $check=Check $p 'Aplicar estes tempos' 120
    $null=Control $p Label 'Na tomada' 20 163 200 27
    $null=Control $p Label 'Na bateria' 225 163 200 27
    $ac=Control $p NumericUpDown '' 20 198 160 32
    $dc=Control $p NumericUpDown '' 225 198 160 32
    $ac.Maximum=1440; $dc.Maximum=1440
    $hint=Info $p $benefit $risk
    @{Check=$check; AC=$ac; DC=$dc; Hint=$hint}
}
$screen=TimerPage 'Tela' 'Tempo para desligar a tela' 'Economiza energia com a tela ociosa.' 'Um tempo curto pode apagar a tela enquanto você lê.'
$sleep=TimerPage 'Suspensão' 'Tempo para suspender a máquina' 'Reduz o consumo quando o PC está ocioso.' 'Pode interromper acesso remoto e pausar downloads.'

$game=Page 'Jogos' 'Modo de Jogo e captura' 'Escolha quais itens quer alterar. A captura desta aba é a do Windows.'
$modeCheck=Check $game 'Ajustar Modo de Jogo' 115
$mode=Choice $game @('Ligar','Desligar') 20 149
$capCheck=Check $game 'Ajustar captura da Xbox Game Bar' 190
$cap=Choice $game @('Desligar','Ligar') 20 224
$gameHint=Info $game 'O Modo de Jogo prioriza a experiência de jogo. Desligar a captura mantém a gravação da Game Bar fora da sessão de jogo.' 'A Game Bar pode perder a função de gravar. A mudança pode exigir novo login.'
$visual=Page 'Visual' 'Animações e transparência' 'Ajuste os efeitos da interface separadamente.'
$animCheck=Check $visual 'Ajustar animações da barra de tarefas' 115
$anim=Choice $visual @('Desligar','Ligar') 20 149
$transCheck=Check $visual 'Ajustar transparência' 190
$trans=Choice $visual @('Desligar','Ligar') 20 224
$visualHint=Info $visual 'Simplifica a interface e reduz efeitos visuais.' 'Muda a aparência. Se usa barra personalizada, teste o ocultamento automático após a mudança. Pode exigir novo login.'

$mouse=Page 'Mouse' 'Aceleração do ponteiro' 'Ajusta a opção de aprimorar a precisão do ponteiro. A velocidade e o DPI continuam como estavam.'
$mouseCheck=Check $mouse 'Ajustar aceleração do ponteiro' 125
$mouseChoice=Choice $mouse @('Desligar','Ligar') 20 170
$mouseHint=Info $mouse 'Desligar dá um movimento mais previsível em apps que usam o ponteiro do Windows.' 'O movimento pode parecer mais lento ou rápido até você se acostumar. Jogos com entrada bruta podem ignorar esse ajuste.'
$mouseHint.Text='Recomendação: teste desligar se prefere movimento linear. Para uso geral, mantenha o comportamento que já funciona para você.'

$catalog=[ordered]@{'Firefox'='Mozilla.Firefox';'Chrome'='Google.Chrome';'7-Zip'='7zip.7zip';'Steam'='Valve.Steam';'Discord'='Discord.Discord';'Spotify'='Spotify.Spotify';'VLC'='VideoLAN.VLC';'OBS Studio'='OBSProject.OBSStudio';'Flow Launcher'='Flow-Launcher.Flow-Launcher';'Windhawk'='RamenSoftware.Windhawk';'PowerToys'='Microsoft.PowerToys';'LibreOffice'='TheDocumentFoundation.LibreOffice'}
$apps=Page 'Instalar apps' 'Instalar aplicativos' 'Marque os apps ou informe um ID exato. O WinGet pode solicitar internet, termos ou privilégios de administrador.'
$appList=Control $apps CheckedListBox '' 20 118 845 139
$appList.CheckOnClick=$true; $appList.MultiColumn=$true; $appList.ColumnWidth=230
foreach($name in $catalog.Keys){$null=$appList.Items.Add($name)}
$null=Control $apps Label 'ID adicional (opcional)' 20 262 285 25
$extra=Control $apps TextBox '' 20 292 295 29
$install=Control $apps Button 'Instalar selecionados' 331 288 215 36
$null=Control $apps Label 'Benefício: reinstalação em lote. Risco: instaladores podem adicionar serviços e ocupar espaço. Recomendação: selecione só o que você usa.' 20 347 845 58

$remove=Page 'Excluir apps' 'Aplicativos instalados' 'Pesquise por nome ou desenvolvedor. A lista reúne programas desktop e pacotes do perfil atual, incluindo aplicativos do Windows.'
$null=Control $remove Label 'Buscar aplicativo' 20 105 270 23
$filter=Control $remove TextBox '' 20 130 285 31
$originFilter=Choice $remove @('Todas as origens','Desktop','Windows / Microsoft','Microsoft Store / MSIX') 318 129
$originFilter.Width=190
$refresh=Control $remove Button 'Atualizar lista' 520 126 126 33
$native=Control $remove Button 'Configurações do Windows' 657 126 221 33
$grid=Control $remove ListView '' 20 170 915 169
$grid.Anchor='Top,Left,Right'
$grid.View='Details'
$grid.FullRowSelect=$true; $grid.MultiSelect=$true; $grid.HideSelection=$false
$grid.BorderStyle='FixedSingle'
foreach($col in @(@('Aplicativo',320),@('Origem',160),@('Versão',140),@('Estado',150))){
    $null=$grid.Columns.Add($col[0],[int]$col[1])
}
$uninstall=Control $remove Button 'Desinstalar seleção' 20 349 214 34
$uninstall.Enabled=$false
$appCount=Control $remove Label 'Abra esta aba para carregar a lista.' 246 357 670 23
$appCount.ForeColor=$muted
$advanced=Check $remove 'Modo avançado — sei o que estou fazendo e assumo todos os riscos' 388
$risk=Control $remove Label 'O modo avançado libera itens com alerta. Bloqueios do Windows e componentes essenciais continuam restritos.' 20 419 900 27
$setupApps=Check $remove 'Filtrar apps que aparecem no autounattend' 451
$risk.ForeColor=$muted
$script:Inventory=@()
$script:InventoryLoaded=$false
$script:InventoryWarning=''
function Fill-AppList {
    $query=$filter.Text.Trim()
    $origin=[string]$originFilter.SelectedItem
    $grid.BeginUpdate()
    try {
        $grid.Items.Clear()
        foreach($app in $script:Inventory){
            if($origin -ne 'Todas as origens' -and $app.Origin -ne $origin){continue}
            if($setupApps.Checked -and !(Test-SetupApp $app)){continue}
            if($query -and ($app.Name + ' ' + $app.Publisher).IndexOf($query,[StringComparison]::OrdinalIgnoreCase) -lt 0){continue}
            $item=New-Object Windows.Forms.ListViewItem($app.Name)
            $null=$item.SubItems.Add($app.Origin)
            $null=$item.SubItems.Add($app.Version)
            $status=if($app.CanRemove){'Pode desinstalar'}elseif($app.AdvancedOnly){'Modo avançado'}else{'Bloqueado'}
            $null=$item.SubItems.Add($status)
            if(!$app.CanRemove){$item.ForeColor=$muted}
            $item.Tag=$app
            Set-LauncherRowToolTip $grid $item
            $null=$grid.Items.Add($item)
        }
    } finally {$grid.EndUpdate()}
    if($script:InventoryLoaded){
        $appCount.Text="$($grid.Items.Count) de $($script:Inventory.Count) itens exibidos. $script:InventoryWarning"
    }
    $uninstall.Enabled=$false
}
function Load-AppList {
    $form.UseWaitCursor=$true
    $appCount.Text='Buscando aplicativos instalados...'
    $appCount.Update()
    try{
        $script:InventoryWarning=''
        $script:Inventory=@(Get-InstalledApps -WarningVariable warnings -WarningAction SilentlyContinue | Sort-Object Name,Origin,Identity -Unique)
        if($warnings){$script:InventoryWarning='A lista pode estar incompleta.'; foreach($warning in $warnings){Note $warning.Message}}
        $script:InventoryLoaded=$true
        Fill-AppList
    } catch { Note "Falha na leitura dos aplicativos: $($_.Exception.Message)" }
    finally { $form.UseWaitCursor=$false }
}
$refresh.Add_Click({Load-AppList})
$filter.Add_TextChanged({Fill-AppList})
$originFilter.Add_SelectedIndexChanged({Fill-AppList})
$grid.Add_SelectedIndexChanged({
    $selected=@(foreach($item in $grid.SelectedItems){$item.Tag})
    $uninstall.Enabled=(!$script:Child -and $selected.Count -gt 0 -and !($selected | Where-Object {!(Test-RemovalAllowed $_ $advanced.Checked)}))
})
$advanced.Add_CheckedChanged({Fill-AppList})
$setupApps.Add_CheckedChanged({Fill-AppList})
$tabs.Add_SelectedIndexChanged({if($tabs.SelectedTab -eq $remove -and !$script:InventoryLoaded){Load-AppList}})

$maintenance=Page 'Manutenção' 'Ferramentas do Windows' 'Abra as ferramentas nativas para revisar atualizações, inicialização, armazenamento e discos.'
(Control $maintenance Button 'Windows Update' 20 120 200 36).Add_Click({Start-Process 'ms-settings:windowsupdate'})
(Control $maintenance Button 'Apps de inicialização' 235 120 220 36).Add_Click({Start-Process 'ms-settings:startupapps'})
(Control $maintenance Button 'Armazenamento' 470 120 205 36).Add_Click({Start-Process 'ms-settings:storagesense'})
(Control $maintenance Button 'Otimizar unidades' 20 173 200 36).Add_Click({Start-Process "$env:SystemRoot\System32\dfrgui.exe"})
(Control $maintenance Button 'Histórico de confiabilidade' 235 173 220 36).Add_Click({Start-Process "$env:SystemRoot\System32\perfmon.exe" -ArgumentList '/rel'})
(Control $maintenance Button 'Gerenciador de tarefas' 470 173 205 36).Add_Click({Start-Process "$env:SystemRoot\System32\taskmgr.exe"})
(Control $maintenance Button 'Diagnóstico DirectX' 685 173 200 36).Add_Click({Start-Process "$env:SystemRoot\System32\dxdiag.exe"})
$null=Control $maintenance Label 'Use o histórico para cruzar travamentos com atualizações e o Gerenciador de Tarefas para medir CPU e memória antes e depois. Para SSDs, mantenha a manutenção automática do Windows.' 20 248 875 80

$graphics=Page 'Gráficos' 'GPU por jogo' 'Use a preferência gráfica do Windows para selecionar uma GPU por aplicativo. Escolha um executável para localizar a pasta ou copiar o caminho.'
$gpuLabel=if($gpu.Count){$gpu -join ' / '}else{'Nenhum adaptador foi identificado.'}
$null=Control $graphics Label "Adaptadores detectados: $gpuLabel" 20 115 900 33
$pickGame=Control $graphics Button 'Escolher executável do jogo' 20 153 255 35
$copyGame=Control $graphics Button 'Copiar caminho' 290 153 172 35
$nativeGraphics=Control $graphics Button 'Abrir configurações gráficas' 477 153 275 35
$gamePath=Control $graphics TextBox '' 20 203 891 31
$gamePath.ReadOnly=$true; $copyGame.Enabled=$false
$gpuHint=Info $graphics 'Te dá controle sobre qual GPU o Windows deve preferir para um aplicativo.' 'A GPU dedicada pode gastar mais bateria e aquecer mais. O jogo pode ter seu próprio seletor.' 
$gpuHint.Text='Recomendação: em máquinas com GPU integrada e dedicada, teste Alto desempenho só nos jogos que precisam. Reinicie o jogo depois.'
$pickGame.Add_Click({
    $dialog=New-Object Windows.Forms.OpenFileDialog
    $dialog.Title='Selecione o executável do jogo'; $dialog.Filter='Executável (*.exe)|*.exe'
    $dialog.CheckFileExists=$true
    try{
        if($dialog.ShowDialog($form) -eq 'OK'){$gamePath.Text=$dialog.FileName;$copyGame.Enabled=$true}
    }finally{$dialog.Dispose()}
})
$copyGame.Add_Click({if($gamePath.Text){[Windows.Forms.Clipboard]::SetText($gamePath.Text);Note 'Caminho copiado para usar em Procurar nas Configurações gráficas.'}})
$nativeGraphics.Add_Click({Start-Process 'ms-settings:display-advancedgraphics'})

$clean=Page 'Limpeza' 'Limpeza com prévia' 'Marque as categorias e analise antes de excluir. A prévia considera a idade dos arquivos no perfil em execução.'
$categories=Control $clean CheckedListBox '' 20 111 890 79
$categories.CheckOnClick=$true
foreach($category in $CleanupOptions.Keys){$null=$categories.Items.Add($category)}
$previewClean=Control $clean Button 'Analisar selecionados' 20 201 218 34
$executeClean=Control $clean Button 'Limpar arquivos da prévia' 251 201 244 34
$executeClean.Enabled=$false
$cleanGrid=Control $clean ListView '' 20 246 890 142
$cleanGrid.View='Details';$cleanGrid.FullRowSelect=$true
foreach($column in @(@('Categoria',231),@('Arquivos',90),@('Até',110),@('Efeito',420))){
    $null=$cleanGrid.Columns.Add($column[0],[int]$column[1])
}
$null=Control $clean Label 'Benefício: recupera espaço. Risco: a remoção é permanente. Apagar shaders pode aumentar o tempo do primeiro carregamento dos jogos.' 20 391 900 50
$script:CleanupPreview=@()
function Show-CleanupPreview([string[]]$Selected) {
    $cleanGrid.Items.Clear()
    foreach($category in $Selected){
        $files=@($script:CleanupPreview | Where-Object Category -EQ $category)
        $total=($files | Measure-Object -Property Bytes -Sum).Sum
        $item=New-Object Windows.Forms.ListViewItem($category)
        $null=$item.SubItems.Add($files.Count.ToString())
        $null=$item.SubItems.Add(('{0:N2} MB' -f ($total/1MB)))
        $null=$item.SubItems.Add($CleanupOptions[$category].Note)
        Set-LauncherRowToolTip $cleanGrid $item
        $null=$cleanGrid.Items.Add($item)
    }
    $executeClean.Enabled=$script:CleanupPreview.Count -gt 0
}
$categories.Add_ItemCheck({$script:CleanupPreview=@(); $cleanGrid.Items.Clear(); $executeClean.Enabled=$false})
$previewClean.Add_Click({
    try{
        $selected=@(foreach($item in $categories.CheckedItems){[string]$item})
        if(!$selected.Count){Note 'Marque uma categoria para analisar.';return}
        $form.UseWaitCursor=$true
        $script:CleanupPreview=@(Get-CleanupPreview $selected)
        Show-CleanupPreview $selected
        Note "Prévia concluída: $($script:CleanupPreview.Count) arquivos elegíveis."
    }catch{Note "Falha ao analisar a limpeza: $($_.Exception.Message)"}
    finally{$form.UseWaitCursor=$false}
})
$executeClean.Add_Click({
    if(!$script:CleanupPreview.Count){return}
    $count=$script:CleanupPreview.Count
    if([Windows.Forms.MessageBox]::Show("Apagar permanentemente até $count arquivos listados na prévia?",'Confirmar limpeza','YesNo','Warning') -ne 'Yes'){return}
    $form.UseWaitCursor=$true
    try{
        $result=Invoke-SelectedCleanup $script:CleanupPreview
        Note ("Limpeza: {0} removidos, {1} ignorados, {2:N2} MB em arquivos removidos." -f $result.Removed,$result.Skipped,($result.Bytes/1MB))
    }finally{
        $script:CleanupPreview=@();$cleanGrid.Items.Clear();$executeClean.Enabled=$false;$form.UseWaitCursor=$false
    }
})

$recovery=Page 'Recuperação' 'Restauração e reparo' 'Revise a proteção do sistema antes de mexer em drivers ou remover componentes. Use o reparo de arquivos quando houver sintomas de corrupção.'
$restoreButton=Control $recovery Button 'Abrir Proteção do Sistema' 20 121 246 36
$repair=Control $recovery Button 'Executar DISM e SFC' 280 121 228 36
$null=Control $recovery Label 'Proteção do Sistema: configure o espaço reservado e crie um ponto manual. O ponto ajuda a recuperar configurações e drivers e não substitui uma cópia dos seus arquivos.' 20 183 895 60
$null=Control $recovery Label 'DISM e SFC: reparam componentes e arquivos do Windows. Podem usar disco, CPU e rede durante alguns minutos. Use quando o sistema apresentar falhas e deixe terminar antes de reiniciar.' 20 256 895 63
$null=Control $recovery Label 'Recomendação: deixe a proteção disponível. Se o PC está funcionando normalmente, pule o reparo.' 20 335 895 54
$restoreButton.Add_Click({Start-Process "$env:SystemRoot\System32\SystemPropertiesProtection.exe"})
$repair.Add_Click({
    if([Windows.Forms.MessageBox]::Show('Executar DISM e, se ele concluir com sucesso, SFC? Aguarde o fim antes de reiniciar.','Reparar Windows','YesNo','Question') -ne 'Yes'){return}
    try{Start-Process -FilePath (Join-Path $PSScriptRoot 'RepararWindows.cmd');Note 'Reparo aberto em uma janela separada.'}
    catch{Note "Falha ao iniciar o reparo: $($_.Exception.Message)"}
})

$desktop=Page 'Interface' 'Widgets, arquivos recentes e busca' 'Ajustes opcionais. Marque as linhas que você quer aplicar e escolha o comportamento de cada uma.'
$widgetsCheck=Check $desktop 'Ajustar botão Widgets da barra de tarefas' 106
$widgetsChoice=Choice $desktop @('Ocultar','Mostrar') 20 139
$null=Control $desktop Label 'Benefício: limpa a barra. Efeito: o atalho some, mas o recurso continua disponível no Windows.' 319 139 605 45
$recentCheck=Check $desktop 'Ajustar exibição de arquivos recentes' 196
$recentChoice=Choice $desktop @('Ocultar','Mostrar') 20 229
$null=Control $desktop Label 'Benefício: reduz sugestões. Efeito: também afeta recentes do Iniciar e menus rápidos dos apps.' 319 229 605 45
$searchCheck=Check $desktop 'Ajustar resultados da web na Pesquisa (edições compatíveis)' 285
$searchChoice=Choice $desktop @('Ocultar','Mostrar') 20 318
$searchNative=Control $desktop Button 'Abrir permissões de pesquisa' 20 367 285 34
$edition=[string](Get-ItemPropertyValue -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name EditionID -ErrorAction SilentlyContinue)
$searchSupported=$edition -match '^(Enterprise|Education|IoTEnterprise)'
$searchCheck.Enabled=$searchSupported; $searchChoice.Enabled=$searchSupported
$searchText=if($searchSupported){'Benefício: pesquisa local mais simples. Efeito: remove resultados da web para todos os perfis.'}else{'O bloqueio oficial da web não é compatível com esta edição. Abra as permissões para revisar destaques e conteúdo em nuvem.'}
$null=Control $desktop Label $searchText 319 318 605 53
$searchNative.Add_Click({Start-Process 'ms-settings:search-permissions'})

$drivers=Page 'Drivers' 'Drivers para o seu hardware' 'Confira os modelos detectados e abra o suporte oficial. Em notebooks, procure primeiro o modelo completo no site do fabricante.'
$board=Hardware Win32_BaseBoard | Select-Object -First 1
$pcLine=if($sys){"$($sys.Manufacturer) $($sys.Model)".Trim()}else{'modelo não detectado'}
$boardLine=if($board){"$($board.Manufacturer) $($board.Product)".Trim()}else{'placa-mãe não detectada'}
$null=Control $drivers Label ("Computador: $pcLine" + [Environment]::NewLine + "Placa-mãe: $boardLine" + [Environment]::NewLine + "GPU: $gpuLabel") 20 106 910 91
$driverUpdate=Control $drivers Button 'Abrir Windows Update' 20 212 208 35
$driverOem=Control $drivers Button 'Suporte do fabricante' 240 212 210 35
$driverNvidia=Control $drivers Button 'NVIDIA' 462 212 124 35
$driverAmd=Control $drivers Button 'AMD' 598 212 124 35
$driverIntel=Control $drivers Button 'Intel' 734 212 124 35
$script:OemLink=$null
if($sys){$script:OemLink=Get-OemDriverLink $sys.Manufacturer}
if(!$script:OemLink -and $board){$script:OemLink=Get-OemDriverLink $board.Manufacturer}
$driverOem.Enabled=[bool]$script:OemLink
$gpuNames=$gpu -join ' '
$driverNvidia.Enabled=$gpuNames -match 'NVIDIA|GeForce|Quadro'
$driverAmd.Enabled=($gpuNames -match 'AMD|Radeon') -or ($cpu.Name -match 'AMD|Ryzen')
$driverIntel.Enabled=($gpuNames -match 'Intel') -or ($cpu.Name -match 'Intel')
$driverUpdate.Add_Click({Start-Process 'ms-settings:windowsupdate'})
$driverOem.Add_Click({if($script:OemLink){Start-Process $script:OemLink}})
$driverNvidia.Add_Click({Start-Process 'https://www.nvidia.com/Download/index.aspx'})
$driverAmd.Add_Click({Start-Process 'https://www.amd.com/en/support/download/drivers.html'})
$driverIntel.Add_Click({Start-Process 'https://www.intel.com/content/www/us/en/download-center/home.html'})
$null=Control $drivers Label 'Benefício: encontrar o instalador correto. Risco: um driver incompatível pode causar instabilidade. Confira o modelo, a versão do Windows e se o produto é desktop ou notebook antes de instalar.' 20 281 885 82

$memory=Page 'Medição' 'RAM antes e depois' 'Salve uma referência, aplique o ajuste que quer testar e compare. Use os mesmos apps abertos e o mesmo tempo de repouso depois do login.'
$script:RamBaselinePath=Join-Path (Split-Path -Parent $script:Journal) 'ram-baseline.json'
$baseRam=Control $memory Button 'Medir e salvar referência' 20 110 254 35
$compareRam=Control $memory Button 'Medir e comparar' 289 110 220 35
$ramGrid=Control $memory ListView '' 20 161 887 122
$ramGrid.View='Details'; $ramGrid.FullRowSelect=$true
foreach($col in @(@('Medição',150),@('Registrada em',184),@('RAM em uso',135),@('RAM disponível',145),@('Tempo ligado',143))){
    $null=$ramGrid.Columns.Add($col[0],[int]$col[1])
}
$ramResult=Control $memory Label 'Salve uma referência para começar.' 20 292 902 63
$null=Control $memory Label 'Benefício: mede a diferença observada nesta máquina. Limite: RAM varia com cache e aplicativos. A medição não mede FPS e não muda a compressão de memória.' 20 356 895 58
function Show-RamComparison($Before,$After) {
    $ramGrid.Items.Clear()
    foreach($row in @(@{Label='Referência';Value=$Before},@{Label='Atual';Value=$After})){
        $s=$row.Value
        if(!$s){continue}
        $item=New-Object Windows.Forms.ListViewItem($row.Label)
        $null=$item.SubItems.Add(([DateTimeOffset]::Parse($s.Time).LocalDateTime.ToString('dd/MM/yyyy HH:mm:ss')))
        $null=$item.SubItems.Add(('{0:N0} MiB' -f ($s.UsedKiB/1024)))
        $null=$item.SubItems.Add(('{0:N0} MiB' -f ($s.AvailableKiB/1024)))
        $null=$item.SubItems.Add(('{0} min' -f $s.UptimeMinutes))
        Set-LauncherRowToolTip $ramGrid $item
        $null=$ramGrid.Items.Add($item)
    }
    if($Before -and $After){
        $diff=Compare-RamSamples $Before $After
        $ramResult.Text=('Variação de RAM usada: {0:+#,0;-#,0;0} MiB. Diferença no tempo ligado: {1} min.' -f $diff.DeltaMiB,$diff.BootGapMinutes)
        if($diff.BootGapMinutes -gt 5){$ramResult.Text+=' Repita com tempos mais próximos para comparar melhor.'}
    }elseif($Before){$ramResult.Text='Referência salva. Para comparar depois, mantenha os mesmos apps abertos.'}
}
$memory.Add_Enter({
    try{
        if(!$ramGrid.Items.Count){$before=Read-RamBaseline $script:RamBaselinePath; if($before){Show-RamComparison $before $null}}
    }catch{Note "Não foi possível ler a referência: $($_.Exception.Message)"}
})
$baseRam.Add_Click({
    try{
        if(Test-Path -LiteralPath $script:RamBaselinePath){
            if([Windows.Forms.MessageBox]::Show('Substituir a referência de RAM salva?','Referência de RAM','YesNo','Question') -ne 'Yes'){return}
        }
        $snapshot=Get-RamSample
        Save-RamBaseline $snapshot $script:RamBaselinePath
        Show-RamComparison $snapshot $null
        Note 'Referência de RAM registrada.'
    }catch{Note "Falha na medição: $($_.Exception.Message)"}
})
$compareRam.Add_Click({
    try{
        $before=Read-RamBaseline $script:RamBaselinePath
        if(!$before){Note 'Salve uma referência primeiro.';return}
        Show-RamComparison $before (Get-RamSample)
    }catch{Note "Falha na comparação: $($_.Exception.Message)"}
})

$videos=Page 'Tutoriais' 'Ajustes dos tutoriais' 'Use este mapa para ver onde cada ajuste está. O preset preenche e marca sugestões. Confira as abas antes de clicar em Aplicar.'
$videoList=Control $videos ListView '' 20 123 910 206
$videoList.View='Details';$videoList.FullRowSelect=$true
$null=$videoList.Columns.Add('Ajuste',230)
$null=$videoList.Columns.Add('Onde encontrar',230)
$null=$videoList.Columns.Add('Cobertura',420)
foreach($row in @(
    @('Aceleração do ponteiro','Mouse','Ajuste incluído. Tema presente em kQM-iv7TQz0.'),
    @('Efeitos e desempenho','Energia / Visual / Jogos','Opções individuais do launcher.'),
    @('Apps e navegador','Instalar apps / Excluir apps','Instalação e remoção à sua escolha.'),
    @('Atualizações e drivers','Manutenção','Abre o Windows Update para revisão.'),
    @('GPU por jogo','Gráficos','Atalho do Windows e seletor de executável.'),
    @('Arquivos temporários','Limpeza','Prévia antes de confirmar a remoção.'),
    @('Pontos de restauração','Recuperação','Proteção nativa do Windows.'),
    @('Widgets, busca e recentes','Interface','Preferências individuais; busca depende da edição.'),
    @('Drivers por fabricante','Drivers','Modelos detectados e páginas oficiais.'),
    @('RAM antes e depois','Medição','Referência persistente e comparação.'),
    @('Inicialização rápida e arquivos','Pós-instalação','Preferências reaproveitadas do XML.'),
    @('Compressão de memória','Pós-instalação','Controle opcional com reversão.'),
    @('Lista completa dos vídeos','README','Oito transcrições e amostragem do MP4 de 1155 do ET.')
)){
    $item=New-Object Windows.Forms.ListViewItem($row[0])
    $null=$item.SubItems.Add($row[1]);$null=$item.SubItems.Add($row[2])
    Set-LauncherRowToolTip $videoList $item
    $null=$videoList.Items.Add($item)
}
$preset=Control $videos Button 'Marcar sugestões para jogos' 20 347 285 36
$refButton=Control $videos Button 'Abrir fontes e cobertura' 320 347 235 36
$refButton.Add_Click({
    $readme='"' + (Join-Path $PSScriptRoot 'README.md') + '"'
    Start-Process -FilePath "$env:SystemRoot\System32\notepad.exe" -ArgumentList $readme
})
$null=Control $videos Label 'O preset marca energia, tela, suspensão e Modo de Jogo. Mouse, visual, captura e apps continuam à sua escolha.' 20 397 900 45

$policies=Page 'Políticas' 'Políticas locais do Windows' 'Marque as políticas aqui ou na aba Otimização. O launcher configura os valores equivalentes no Registro e registra a reversão.'
$policyGrid=Control $policies ListView '' 20 110 900 201
$policyGrid.View='Details';$policyGrid.FullRowSelect=$true;$policyGrid.CheckBoxes=$true;$policyGrid.ShowItemToolTips=$true
foreach($column in @(@('Política',457),@('Área',164),@('Disponibilidade',245))){
    $null=$policyGrid.Columns.Add($column[0],[int]$column[1])
}
$policyText=Control $policies Label 'Selecione uma política para ler o efeito. Algumas mudanças afetam todos os perfis e exigem novo login ou uma reinicialização.' 20 324 899 52
$gpedit=Control $policies Button 'Abrir Editor de Política de Grupo' 20 383 279 35
$gpedit.Enabled=Test-Path -LiteralPath "$env:SystemRoot\System32\gpedit.msc"
$gpedit.Add_Click({Start-Process "$env:SystemRoot\System32\mmc.exe" -ArgumentList ('"' + "$env:SystemRoot\System32\gpedit.msc" + '"')})
$policyGrid.Add_SelectedIndexChanged({
    if($policyGrid.SelectedItems.Count){$policyText.Text=$policyGrid.SelectedItems[0].Tag.Effect}
    else{$policyText.Text='Selecione uma política para ler o efeito. Algumas mudanças afetam todos os perfis e exigem novo login ou uma reinicialização.'}
})
$script:PolicySelection=@{}
$script:PolicySync=$false
$osBuild=[int](Get-ItemPropertyValue -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name CurrentBuildNumber -ErrorAction SilentlyContinue)
function Sync-PolicyGrid {
    $script:PolicySync=$true
    $policyGrid.BeginUpdate()
    try{
        $policyGrid.Items.Clear()
        foreach($policy in $PolicyCatalog){
            $state=Get-PolicyState $policy $edition $osBuild ($machine.SelectedIndex -eq 1)
            if($state -eq 'Hidden'){
                $script:PolicySelection.Remove($policy.Id)
                continue
            }
            $item=New-Object Windows.Forms.ListViewItem($policy.Name)
            $null=$item.SubItems.Add($policy.Family)
            $null=$item.SubItems.Add($(if($state -ne 'Available'){'Edição ou versão incompatível'}elseif($policy.Advanced){'Avançada'}else{'Disponível'}))
            if($state -ne 'Available'){$item.ForeColor=$muted}
            $item.Tag=$policy
            Set-LauncherRowToolTip $policyGrid $item
            $item.ToolTipText+=[Environment]::NewLine+$policy.Effect
            $null=$policyGrid.Items.Add($item)
            $item.Checked=($state -eq 'Available' -and [bool]$script:PolicySelection[$policy.Id])
        }
    }finally{$policyGrid.EndUpdate();$script:PolicySync=$false}
}
$policyGrid.Add_ItemCheck({
    param($sender,$eventArgs)
    if($script:PolicySync){return}
    $policy=$sender.Items[$eventArgs.Index].Tag
    if((Get-PolicyState $policy $edition $osBuild ($machine.SelectedIndex -eq 1)) -ne 'Available'){
        $eventArgs.NewValue='Unchecked'
    }
})
$policyGrid.Add_ItemChecked({
    param($sender,$eventArgs)
    if($script:PolicySync){return}
    $script:PolicySelection[$eventArgs.Item.Tag.Id]=$eventArgs.Item.Checked
})

$postSetup=Page 'Pós-instalação' 'Ajustes do autounattend e dos tutoriais' 'Preferências reaproveitadas no Windows já instalado. A lista de apps inspirada no XML fica em Excluir apps.'
$postSetupRows=@(
    @{Name='Inicialização rápida do Windows'; Key='FastStartup'; Options=@('Desligar','Ligar'); Values=@(0,1); Risk='Desligar força inicialização completa após desligar. Pode aumentar o tempo até o login.'},
    @{Name='Extensões dos nomes de arquivos'; Key='HideFileExt'; Options=@('Mostrar','Ocultar'); Values=@(0,1); Risk='Mostrar ajuda a distinguir arquivos como .pdf e .exe. O nome fica mais longo.'},
    @{Name='Arquivos ocultos no Explorador'; Key='ShowHidden'; Options=@('Mostrar','Ocultar'); Values=@(1,2); Risk='Mostrar ajuda a localizar configurações. Pastas ocultas podem conter dados usados por aplicativos.'},
    @{Name='Comando Finalizar tarefa na barra'; Key='EndTask'; Options=@('Ligar','Desligar'); Values=@(1,0); Risk='Facilita encerrar um app travado. Forçar o encerramento pode perder alterações ainda não salvas.'},
    @{Name='Compressão de memória'; Key='MemoryCompression'; Options=@('Ligar','Desligar'); Values=@(1,0); Risk='Desligar pode aumentar a paginação durante jogos. Prefira manter o padrão. Compare nas mesmas condições e reinicie se necessário.'}
)
$y=108
foreach($row in $postSetupRows){
    $row.Check=Check $postSetup $row.Name $y
    $row.Choice=Choice $postSetup $row.Options 20 ($y+28)
    $null=Control $postSetup Label $row.Risk 324 ($y+28) 566 46
    $y+=66
}

$batchSuggest=Control $batch Button 'Marcar recomendações' 20 105 225 36
$batchClear=Control $batch Button 'Desmarcar tudo' 258 105 188 36
$batchRun=Control $batch Button 'Executar selecionados' 461 105 234 36
$batchGrid=Control $batch ListView '' 20 154 900 225
$batchGrid.Name='OptimizationBatch'
$batchGrid.View='Details'; $batchGrid.CheckBoxes=$true; $batchGrid.FullRowSelect=$true
$batchGrid.ShowItemToolTips=$true
foreach($column in @(@('Ajuste',266),@('Valor ou ação',395),@('Aba de configuração',205))){
    $null=$batchGrid.Columns.Add($column[0],[int]$column[1])
}
$batchSummary=Control $batch Label 'Nenhum ajuste marcado.' 20 389 896 42
$batchSummary.ForeColor=$muted
$script:BatchSync=$false
$BatchSettings=@(
    @{Name='Plano de energia'; Check=$powerCheck; Choice=$plan; Page=$power},
    @{Name='Desligar a tela'; Check=$screen.Check; Time=$screen; Page=$tabs.TabPages | Where-Object Text -EQ 'Tela'},
    @{Name='Suspender a máquina'; Check=$sleep.Check; Time=$sleep; Page=$tabs.TabPages | Where-Object Text -EQ 'Suspensão'},
    @{Name='Modo de Jogo'; Check=$modeCheck; Choice=$mode; Page=$game; Key='GameMode'},
    @{Name='Captura da Game Bar'; Check=$capCheck; Choice=$cap; Page=$game; Key='Capture'},
    @{Name='Animações da barra'; Check=$animCheck; Choice=$anim; Page=$visual; Key='Animations'},
    @{Name='Transparência'; Check=$transCheck; Choice=$trans; Page=$visual; Key='Transparency'},
    @{Name='Aceleração do ponteiro'; Check=$mouseCheck; Choice=$mouseChoice; Page=$mouse},
    @{Name='Botão Widgets'; Check=$widgetsCheck; Choice=$widgetsChoice; Page=$desktop; Key='WidgetsButton'},
    @{Name='Arquivos recentes'; Check=$recentCheck; Choice=$recentChoice; Page=$desktop; Key='RecentDocs'},
    @{Name='Resultados web da Pesquisa'; Check=$searchCheck; Choice=$searchChoice; Page=$desktop; Key='SearchWeb'}
)
foreach($row in $postSetupRows){
    $BatchSettings+=@{Name=$row.Name;Check=$row.Check;Choice=$row.Choice;Page=$postSetup;PostSetup=$row}
}
for($i=0;$i -lt $categories.Items.Count;$i++){
    $BatchSettings+=@{Name=[string]$categories.Items[$i];CategoryIndex=$i;Page=$clean}
}
function Update-BatchSummary {
    $count=$batchGrid.CheckedItems.Count
    $batchSummary.Text="$count selecionado(s). A limpeza mostra quantos arquivos encontrou e pede confirmação antes de excluir."
    $batchRun.Enabled=$count -gt 0
}
function Sync-BatchGrid {
    $script:BatchSync=$true
    $batchGrid.BeginUpdate()
    try{
        $batchGrid.Items.Clear()
        $rows=@($BatchSettings)
        foreach($p in $PolicyCatalog){
            $state=Get-PolicyState $p $edition $osBuild ($machine.SelectedIndex -eq 1)
            if($state -eq 'Hidden'){continue}
            $rows+=@{Name=$p.Name;Page=$policies;Policy=$p;State=$state}
        }
        foreach($row in $rows){
            $entry=New-Object Windows.Forms.ListViewItem($row.Name)
            if($row.ContainsKey('CategoryIndex')){
                $checked=$categories.GetItemChecked($row.CategoryIndex)
                $value='Analisar e pedir confirmação'
            }elseif($row.ContainsKey('Policy')){
                $checked=$row.State -eq 'Available' -and [bool]$script:PolicySelection[$row.Policy.Id]
                if($row.State -eq 'Available'){$value=$row.Policy.Effect}
                else{$value='Edição ou versão incompatível';$entry.ForeColor=$muted}
            }else{
                $checked=$row.Check.Checked -and $row.Check.Enabled
                if(!$row.Check.Enabled){$value='Indisponível nesta edição';$entry.ForeColor=$muted}
                elseif($row.ContainsKey('Time')){
                    $value="$($row.Time.AC.Value) min na tomada"
                    if($row.Time.DC.Enabled){$value+=" / $($row.Time.DC.Value) min na bateria"}
                }else{$value=[string]$row.Choice.SelectedItem}
            }
            $null=$entry.SubItems.Add($value)
            $null=$entry.SubItems.Add($row.Page.Text)
            $entry.Tag=$row
            Set-LauncherRowToolTip $batchGrid $entry
            $null=$batchGrid.Items.Add($entry)
            $entry.Checked=$checked
        }
    }finally{
        $batchGrid.EndUpdate()
        $script:BatchSync=$false
        Update-BatchSummary
    }
}
$batchGrid.Add_ItemCheck({
    param($sender,$eventArgs)
    if($script:BatchSync){return}
    $row=$sender.Items[$eventArgs.Index].Tag
    if(($row.ContainsKey('Check') -and !$row.Check.Enabled) -or ($row.ContainsKey('Policy') -and $row.State -ne 'Available')){$eventArgs.NewValue='Unchecked'}
})
$batchGrid.Add_ItemChecked({
    param($sender,$eventArgs)
    if($script:BatchSync){return}
    $row=$eventArgs.Item.Tag
    if($row.ContainsKey('CategoryIndex')){$categories.SetItemChecked($row.CategoryIndex,$eventArgs.Item.Checked)}
    elseif($row.ContainsKey('Policy')){$script:PolicySelection[$row.Policy.Id]=$eventArgs.Item.Checked}
    else{$row.Check.Checked=$eventArgs.Item.Checked}
    Update-BatchSummary
})
$batchGrid.Add_DoubleClick({
    if($batchGrid.SelectedItems.Count){$tabs.SelectedTab=$batchGrid.SelectedItems[0].Tag.Page}
})
$batchClear.Add_Click({
    foreach($row in $BatchSettings){
        if($row.ContainsKey('CategoryIndex')){$categories.SetItemChecked($row.CategoryIndex,$false)}
        else{$row.Check.Checked=$false}
    }
    $script:PolicySelection.Clear()
    Sync-BatchGrid
})
$tabs.Add_SelectedIndexChanged({
    if($tabs.SelectedTab -eq $batch){Sync-BatchGrid}
    if($tabs.SelectedTab -eq $policies){Sync-PolicyGrid}
})
$machine.Add_SelectedIndexChanged({
    if($machine.SelectedIndex -eq 1){$script:PolicySelection.Remove('PolicySensors')}
    Sync-PolicyGrid
    Sync-BatchGrid
})

$apply=Control $form Button 'Revisar otimização' 14 587 230 36
$undo=Control $form Button 'Desfazer ajustes' 256 587 175 36
$apply.Anchor='Bottom,Left'; $undo.Anchor='Bottom,Left'
foreach($b in @($apply,$review,$install,$uninstall,$preset,$nativeGraphics,$executeClean,$restoreButton,$baseRam,$batchRun)){Appearance $b $true}
foreach($b in @($undo,$refresh,$native,$refButton,$pickGame,$copyGame,$previewClean,$repair,$searchNative,$driverUpdate,$driverOem,$driverNvidia,$driverAmd,$driverIntel,$compareRam,$batchSuggest,$batchClear,$gpedit)+@($maintenance.Controls | Where-Object {$_ -is [Windows.Forms.Button]})){Appearance $b $false}
function Recommend {
    $isNotebook=$machine.SelectedIndex -eq 1
    $r=Get-Recommendation ([string]$purpose.SelectedItem) $isNotebook $ram
    $plan.SelectedItem=$r.Plan
    $screen.AC.Value=$r.Screen; $screen.DC.Value=$r.BatteryScreen; $screen.DC.Enabled=$isNotebook
    $sleep.AC.Value=$r.Sleep; $sleep.DC.Value=$r.BatterySleep; $sleep.DC.Enabled=$isNotebook
    $powerHint.Text="Recomendação: $($r.Plan) para $($purpose.SelectedItem)."
    $screen.Hint.Text="Recomendação: $($r.Screen) min na tomada e $($r.BatteryScreen) min na bateria."
    $sleep.Hint.Text="Recomendação: $($r.Sleep) min na tomada e $($r.BatterySleep) min na bateria."
    $gameHint.Text="Recomendação: $($r.Game) o Modo de Jogo. Mantenha a captura se usa a Game Bar."
    $visualHint.Text="Recomendação: $($r.Visual)"
}
$review.Add_Click({Recommend; $tabs.SelectedTab=$batch})
$batchSuggest.Add_Click({
    Recommend
    foreach($control in @($powerCheck,$screen.Check,$sleep.Check)){$control.Checked=$true}
    if($purpose.SelectedItem -in 'Jogos','Uso misto'){$modeCheck.Checked=$true;$mode.SelectedItem='Ligar'}
    Sync-BatchGrid
    Note 'Recomendações marcadas para revisão. Nenhum ajuste foi executado.'
})
$preset.Add_Click({
    $purpose.SelectedItem='Jogos'
    Recommend
    foreach($control in @($powerCheck,$screen.Check,$sleep.Check,$modeCheck)){$control.Checked=$true}
    $mode.SelectedItem='Ligar'
    Note 'Sugestões de jogos marcadas. Revise as abas e clique em Aplicar quando quiser.'
    $tabs.SelectedTab=$batch
})
Recommend
function Invoke-OptimizationBatch {
    try {
        $timers=@{}
        if($screen.Check.Checked){
            $timers['ac:SUB_VIDEO:VIDEOIDLE']=$screen.AC.Value
            if($screen.DC.Enabled){$timers['dc:SUB_VIDEO:VIDEOIDLE']=$screen.DC.Value}
        }
        if($sleep.Check.Checked){
            $timers['ac:SUB_SLEEP:STANDBYIDLE']=$sleep.AC.Value
            if($sleep.DC.Enabled){$timers['dc:SUB_SLEEP:STANDBYIDLE']=$sleep.DC.Value}
        }
        $selectedSettings=@($BatchSettings | Where-Object { $_.ContainsKey('Check') -and $_.Check.Checked -and $_.Check.Enabled })
        $isNotebook=$machine.SelectedIndex -eq 1
        $selectedPolicies=@($PolicyCatalog | Where-Object {
            $script:PolicySelection[$_.Id] -and (Get-PolicyState $_ $edition $osBuild $isNotebook) -eq 'Available'
        })
        $cleanup=@()
        $cleanCategories=@(foreach($item in $categories.CheckedItems){[string]$item})
        if(!$selectedSettings.Count -and !$selectedPolicies.Count -and !$cleanCategories.Count){Note 'Marque pelo menos um ajuste.';return}
        if($cleanCategories.Count){
            $cleanup=@(Get-CleanupPreview $cleanCategories)
            $script:CleanupPreview=$cleanup
            Show-CleanupPreview $cleanCategories
            if($cleanup.Count){
                $size=($cleanup | Measure-Object Bytes -Sum).Sum
            }else{Note 'Nenhum arquivo elegível nas categorias selecionadas.'}
        }
        $disableMemory=@($selectedSettings | Where-Object { $_.ContainsKey('PostSetup') -and $_.PostSetup.Key -eq 'MemoryCompression' -and $_.Choice.SelectedItem -eq 'Desligar' }).Count -gt 0
        if($cleanup.Count -or $selectedPolicies.Count -or $disableMemory){
            $lines=@()
            if($selectedPolicies.Count){
                $lines+="Políticas locais: $($selectedPolicies.Count). Algumas afetam todos os perfis e exigem reinicialização."
                $lines+=($selectedPolicies.Name -join ', ')
            }
            foreach($advancedPolicy in ($selectedPolicies | Where-Object Advanced)){
                $lines+="$($advancedPolicy.Name) — $($advancedPolicy.Effect)"
            }
            if($disableMemory){$lines+='Desligar a compressão de memória pode aumentar a paginação durante os jogos.'}
            if($cleanup.Count){
                $lines+=('A limpeza exclui permanentemente até {0} arquivos ({1:N2} MB).' -f $cleanup.Count,($size/1MB))
            }
            $lines+='Executar o lote selecionado?'
            if([Windows.Forms.MessageBox]::Show(($lines -join [Environment]::NewLine),'Confirmar otimização','YesNo','Warning') -ne 'Yes'){
                Note 'Lote cancelado.';return
            }
        }
        $selected=if($powerCheck.Checked){[string]$plan.SelectedItem}else{'Manter plano atual'}
        if($selected -ne 'Manter plano atual' -or $timers.Count){
            Set-LauncherPlan $selected $timers
            Note 'Ajustes de energia gravados.'
        }
        foreach($row in ($selectedSettings | Where-Object { $_.ContainsKey('Key') })){
            Set-Preference $row.Key ([int]($row.Choice.SelectedItem -in 'Ligar','Mostrar'))
            Note "$($row.Name): $($row.Choice.SelectedItem)."
        }
        if($mouseCheck.Checked){
            Set-MouseAcceleration ($mouseChoice.SelectedItem -eq 'Ligar')
            Note "Aceleração do ponteiro: $($mouseChoice.SelectedItem)."
        }
        foreach($entry in ($selectedSettings | Where-Object {$_.ContainsKey('PostSetup')})){
            $row=$entry.PostSetup
            $value=[int]$row.Values[$row.Choice.SelectedIndex]
            if($row.Key -eq 'MemoryCompression'){Set-LauncherMemoryCompression ([bool]$value)}
            else{Set-Preference $row.Key $value}
            Note "$($row.Name): $($row.Choice.SelectedItem)."
        }
        foreach($policy in $selectedPolicies){
            Set-OptimizationPolicy $policy.Id $edition $osBuild $isNotebook
            Note "Política configurada: $($policy.Name)."
        }
        if($cleanup.Count){
            $result=Invoke-SelectedCleanup $cleanup
            Note ('Limpeza: {0} removidos, {1} ignorados, {2:N2} MB em arquivos removidos.' -f $result.Removed,$result.Skipped,($result.Bytes/1MB))
            $script:CleanupPreview=@();$cleanGrid.Items.Clear();$executeClean.Enabled=$false
        }
        Note 'Concluído. Alguns efeitos podem exigir novo login.'
    }catch{Note "Aplicação interrompida: $($_.Exception.Message). Use Desfazer para reverter ajustes registrados."}
}
$apply.Add_Click({$tabs.SelectedTab=$batch})
$batchRun.Add_Click({Invoke-OptimizationBatch})
$undo.Add_Click({
    try {
        if(!(@(Read-Undo).Count)){Note 'Nenhum ajuste registrado.';return}
        if([Windows.Forms.MessageBox]::Show('Desfazer as configurações registradas pelo launcher?','Desfazer','YesNo','Question') -ne 'Yes'){return}
        Undo-LauncherChanges
        Note 'Ajustes revertidos. Alguns efeitos podem exigir novo login.'
    }catch{Note "Reversão interrompida: $($_.Exception.Message)"}
})

$timer=New-Object Windows.Forms.Timer; $timer.Interval=500
$script:Queue=New-Object 'System.Collections.Generic.Queue[object]'
$script:Child=$null
$script:RefreshAfterBatch=$false
function Next-App {
    while($script:Queue.Count){
        $job=$script:Queue.Dequeue()
        try{
            $script:Child=Start-Process -FilePath $job.File -ArgumentList $job.Args -PassThru
            $script:ChildLabel=$job.Label
            Note "WinGet: $($job.Label). Acompanhe na janela do instalador."
            return
        }catch{Note "Falha ao abrir WinGet: $($_.Exception.Message)"}
    }
    $timer.Stop()
    $install.Enabled=$true; $refresh.Enabled=$true
    if($script:RefreshAfterBatch){
        $script:RefreshAfterBatch=$false
        Load-AppList
    }
}
$timer.Add_Tick({
    if($script:Child -and $script:Child.HasExited){
        $exit=$script:Child.ExitCode
        if($exit -eq 0){Note "Concluído: $script:ChildLabel."}
        else{Note "WinGet retornou $exit para $script:ChildLabel."}
        $script:Child.Dispose();$script:Child=$null
        Next-App
    }
})
function Queue-Apps($operation,[string[]]$ids) {
    $command=Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if(!$command){Note 'WinGet ausente. Atualize o Instalador de Aplicativo na Microsoft Store.';return}
    if(!$ids.Count){Note 'Informe ou selecione pelo menos um ID.';return}
    foreach($id in $ids){if(!(Test-PackageId $id)){Note "ID inválido: $id";return}}
    $script:Winget=$command.Source
    foreach($id in ($ids|Select-Object -Unique)){
        $argsList=@($operation,'--id',$id,'--exact')
        if($operation -eq 'install'){$argsList+=@('--source','winget')}
        $script:Queue.Enqueue(@{File=$script:Winget;Args=$argsList;Label="$operation $id"})
    }
    foreach($b in @($install,$uninstall,$refresh)){$b.Enabled=$false}
    $script:RefreshAfterBatch=$script:InventoryLoaded
    $timer.Start()
    Next-App
}
$install.Add_Click({
    $ids=@(foreach($name in $appList.CheckedItems){$catalog[$name]})
    if($extra.Text.Trim()){$ids+=$extra.Text.Trim()}
    Queue-Apps 'install' $ids
})
$uninstall.Add_Click({
    if($script:Child -or $script:Queue.Count){return}
    $chosen=@(foreach($item in $grid.SelectedItems){$item.Tag})
    if(!$chosen.Count -or ($chosen | Where-Object {!(Test-RemovalAllowed $_ $advanced.Checked)})){return}
    $names=@(foreach($item in $chosen){ "$($item.Name) ($($item.Origin))" })
    $message='Desinstalar os aplicativos abaixo? Dados ou preferências podem ser removidos.' +
        [Environment]::NewLine + [Environment]::NewLine + ($names -join [Environment]::NewLine)
    if([Windows.Forms.MessageBox]::Show($message,'Confirmar desinstalação','YesNo','Warning') -ne 'Yes'){return}
    try{
        $command=Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        $winget=if($command){$command.Source}
        $jobs=@(foreach($app in $chosen){Get-UninstallJob $app $winget $advanced.Checked})
        foreach($job in $jobs){$script:Queue.Enqueue($job)}
        foreach($b in @($install,$uninstall,$refresh)){$b.Enabled=$false}
        $script:RefreshAfterBatch=$true
        $timer.Start()
        Next-App
    }catch{Note "Desinstalação indisponível: $($_.Exception.Message)"}
})
$native.Add_Click({Start-Process 'ms-settings:appsfeatures'})
$form.Add_FormClosing({
    param($sender,$eventArgs)
    if($script:Child -or $script:Queue.Count){
        if([Windows.Forms.MessageBox]::Show('Ao fechar, a fila é descartada. O instalador já iniciado pode continuar. Fechar?','Fila','YesNo','Question') -ne 'Yes'){$eventArgs.Cancel=$true}
    }
})
foreach($tabPage in $tabs.TabPages){Register-LauncherPage $tabPage}
$tabs.Add_SelectedIndexChanged({Update-LauncherPage $tabs.SelectedTab})
$form.Add_Shown({Update-LauncherPage $tabs.SelectedTab})
$tabs.Add_SizeChanged({Update-LauncherPage $tabs.SelectedTab})
try {
    if($SmokeTest){
        if(!$appIcon -or !$appLogo -or !$form.ShowIcon){throw 'Identidade visual ausente.'}
        if($tabs.TabCount -ne 20 -or $plan.Items.Count -ne 4 -or $appList.Items.Count -ne 12){throw "Falha na montagem da interface. Abas=$($tabs.TabCount) Planos=$($plan.Items.Count) Apps=$($appList.Items.Count)"}
        $script:Inventory=@(
            [pscustomobject]@{Name='Calculadora';Origin='Windows / Microsoft';Publisher='Microsoft';Version='1.0';CanRemove=$true;AdvancedOnly=$false},
            [pscustomobject]@{Name='Componente protegido';Origin='Desktop';Publisher='Microsoft';Version='1.0';CanRemove=$false;AdvancedOnly=$false},
            [pscustomobject]@{Name='Exemplo de app integrado';Origin='Windows / Microsoft';Publisher='Microsoft';Version='1.0';CanRemove=$false;AdvancedOnly=$true}
        )
        $script:InventoryLoaded=$true
        Fill-AppList
        if($grid.Items.Count -ne 3 -or $grid.Items[1].SubItems[3].Text -ne 'Bloqueado' -or $grid.Items[2].SubItems[3].Text -ne 'Modo avançado'){throw 'Falha ao montar a lista de aplicativos.'}
        $filter.Text='calcu'
        if($grid.Items.Count -ne 1 -or $grid.Items[0].Text -ne 'Calculadora'){throw 'Falha no filtro de aplicativos.'}
        $tabs.SelectedTab=$batch
        $null=$batchGrid.Handle
        Sync-BatchGrid
        $expected=if($machine.SelectedIndex -eq 1){37}else{38}
        if($batchGrid.Items.Count -ne $expected){throw 'Lista de otimização incompleta.'}
        $batchGrid.Items[0].Checked=$true
        if(!$powerCheck.Checked){throw 'A seleção em lote não sincronizou o plano.'}
        $batchGrid.Items[0].Checked=$false
        if($powerCheck.Checked){throw 'A desmarcação em lote não sincronizou o plano.'}
        $originalMachine=$machine.SelectedIndex
        $machine.SelectedIndex=0
        $script:PolicySelection['PolicySensors']=$true
        $machine.SelectedIndex=1
        if($script:PolicySelection.ContainsKey('PolicySensors') -or
            @($policyGrid.Items | Where-Object Text -EQ 'Desativar sensores').Count -or
            @($batchGrid.Items | Where-Object Text -EQ 'Desativar sensores').Count){
            throw 'Sensores foram incluídos no perfil Notebook.'
        }
        $machine.SelectedIndex=$originalMachine
        $script:SimulatedOptimizations=@()
        function Set-Preference($Key,$Value){$script:SimulatedOptimizations+="$Key=$Value"}
        function Set-LauncherPlan($Plan,$Timers){throw 'Um plano desmarcado entrou na fila.'}
        function Set-MouseAcceleration($Enabled){throw 'Um ajuste de mouse desmarcado entrou na fila.'}
        $batchGrid.Items[3].Checked=$true
        Invoke-OptimizationBatch
        if(($script:SimulatedOptimizations -join ',') -ne 'GameMode=1'){throw 'O lote não aplicou somente o item selecionado.'}
        $batchGrid.Items[3].Checked=$false
        $log.Clear()
        $form.CreateControl()
        $originalSize=$form.Size
        $form.Size=$form.MinimumSize
        foreach($page in $tabs.TabPages){
            $tabs.SelectedTab=$page
            Update-LauncherPage $page
            foreach($entry in $page.Tag){
                $c=$entry.Control
                if($c -is [Windows.Forms.Label] -and $c.Height -lt (Get-LauncherTextHeight $c $c.Width)){
                    throw "Texto cortado em $($page.Text): $($c.Text)"
                }
            }
        }
        $form.Size=$originalSize
        $tabs.SelectedTab=$welcome
        if($PreviewPath){
            $filter.Clear()
            $demo=[pscustomobject]@{Time='2026-12-13T15:00:00Z';Boot='2026-12-13T14:40:00Z';UptimeMinutes=20;TotalKiB=16000000;UsedKiB=6400000;AvailableKiB=9600000}
            $demoAfter=[pscustomobject]@{Time='2026-12-13T15:04:00Z';Boot=$demo.Boot;UptimeMinutes=24;TotalKiB=16000000;UsedKiB=6150000;AvailableKiB=9850000}
            Show-RamComparison $demo $demoAfter
            $purpose.SelectedItem='Jogos'
            Recommend
            foreach($control in @($powerCheck,$screen.Check,$sleep.Check,$modeCheck)){$control.Checked=$true}
            $target=$tabs.TabPages | Where-Object Text -EQ $PreviewTab | Select-Object -First 1
            if(!$target){throw "Aba de prévia inexistente: $PreviewTab"}
            $tabs.SelectedTab=$target
            $form.Show()
            [Windows.Forms.Application]::DoEvents()
            if($tabs.SelectedTab -eq $batch){Sync-BatchGrid}
            $bitmap=New-Object Drawing.Bitmap($form.Width,$form.Height)
            try {
                $form.DrawToBitmap($bitmap,(New-Object Drawing.Rectangle(0,0,$bitmap.Width,$bitmap.Height)))
                $bitmap.Save($PreviewPath,[Drawing.Imaging.ImageFormat]::Png)
            } finally { $bitmap.Dispose() }
        }
        'Interface, inventário de exemplo e filtro verificados sem alterar o Windows.'
    }else{Note 'Selecione apenas os ajustes desejados.';[void]$form.ShowDialog()}
}finally{
    $timer.Dispose();$form.Dispose()
    if($appIcon){$appIcon.Dispose()}
    if($appLogo){$appLogo.Dispose()}
    $mutex.ReleaseMutex();$mutex.Dispose()
}

