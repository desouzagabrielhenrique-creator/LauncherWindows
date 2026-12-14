function Invoke-LauncherOperation($Owner,[string]$Title,[string]$ScriptFile,[string]$Command,[hashtable]$Parameters=@{}) {
    $runspace=[runspacefactory]::CreateRunspace()
    $worker=[powershell]::Create()
    $dialog=New-Object Windows.Forms.Form
    $poll=New-Object Windows.Forms.Timer
    try{
        $runspace.ApartmentState='STA'
        $runspace.ThreadOptions='ReuseThread'
        $runspace.Open()
        $worker.Runspace=$runspace
        $null=$worker.AddScript({
            param($File,$Command,$Parameters)
            $ErrorActionPreference='Stop'
            . $File
            & $Command @Parameters
        }).AddArgument($ScriptFile).AddArgument($Command).AddArgument($Parameters)

        $dialog.Text=$Title
        $dialog.StartPosition='CenterParent'
        $dialog.FormBorderStyle='FixedDialog'
        $dialog.ShowInTaskbar=$false
        $dialog.ControlBox=$false
        $dialog.ClientSize=[Drawing.Size]::new(360,75)
        $bar=New-Object Windows.Forms.ProgressBar
        $bar.SetBounds(16,22,328,25)
        $bar.Style='Marquee'
        $dialog.Controls.Add($bar)

        $job=$worker.BeginInvoke()
        if(!$job.IsCompleted){
            $dialog.Add_FormClosing({
                param($sender,$eventArgs)
                if(!$job.IsCompleted){$eventArgs.Cancel=$true}
            })
            $poll.Interval=100
            $poll.Add_Tick({if($job.IsCompleted){$dialog.Close()}})
            $poll.Start()
            [void]$dialog.ShowDialog($Owner)
        }
        $result=$worker.EndInvoke($job)
        [pscustomobject]@{
            Items=@(foreach($item in $result){$item})
            Warnings=@(foreach($warning in $worker.Streams.Warning){$warning.Message})
        }
    }finally{
        $poll.Dispose()
        $dialog.Dispose()
        $worker.Dispose()
        $runspace.Dispose()
    }
}

function Get-LauncherTextHeight($Control,[int]$Width) {
    if(!$Control.Text){return 0}
    $inset=if($Control -is [Windows.Forms.CheckBox]){25}elseif($Control -is [Windows.Forms.Button]){18}else{4}
    $space=[Drawing.Size]::new([Math]::Max(24,$Width-$inset),4096)
    $flags=[Windows.Forms.TextFormatFlags]::WordBreak -bor [Windows.Forms.TextFormatFlags]::NoPrefix
    $size=[Windows.Forms.TextRenderer]::MeasureText($Control.Text,$Control.Font,$space,$flags)
    return [int]($size.Height+4)
}

function Register-LauncherPage($Page) {
    $layout=@(foreach($control in $Page.Controls){
        [pscustomobject]@{Control=$control;X=$control.Left;Y=$control.Top;Width=$control.Width;Height=$control.Height}
    })
    $Page.Tag=$layout
    foreach($entry in $layout){
        $control=$entry.Control
        $control.Anchor='Top,Left'
        if($control -is [Windows.Forms.Label]){
            $control.AutoSize=$false
            $control.AutoEllipsis=$false
            $control.UseMnemonic=$false
            $control.Add_TextChanged({
                param($sender,$args)
                if($sender.Parent.Visible){Update-LauncherPage $sender.Parent}
            })
        }
        if($control -is [Windows.Forms.ListView] -or $control -is [Windows.Forms.CheckedListBox]){
            if($control -is [Windows.Forms.ListView]){
                $control.ShowItemToolTips=$true
                if($control.Name -eq 'OptimizationBatch'){continue}
                $control.Add_DoubleClick({
                    param($sender,$args)
                    if(!$sender.SelectedItems.Count){return}
                    $item=$sender.SelectedItems[0]
                    $details=for($i=0;$i -lt $item.SubItems.Count;$i++){
                        '{0} — {1}' -f $sender.Columns[$i].Text,$item.SubItems[$i].Text
                    }
                    [void][Windows.Forms.MessageBox]::Show(($details -join [Environment]::NewLine),'Detalhes do item')
                })
            }
        }
    }
}

function Update-LauncherPage($Page) {
    if(!$Page -or !$Page.Tag -or $script:PageLayoutRunning){return}
    $script:PageLayoutRunning=$true
    $position=$Page.AutoScrollPosition
    $Page.SuspendLayout()
    try {
        $Page.AutoScrollPosition=[Drawing.Point]::Empty
        $canvas=[Math]::Max(870,($Page.ClientSize.Width-25))
        $occupied=New-Object 'System.Collections.Generic.List[Drawing.Rectangle]'
        $shift=0
        $bottom=0
        foreach($row in ($Page.Tag | Group-Object Y | Sort-Object {[int]$_.Name})){
            $planned=@(foreach($entry in $row.Group){
                $c=$entry.Control
                $width=[Math]::Min($entry.Width,($canvas-$entry.X))
                $height=$entry.Height
                if($c -is [Windows.Forms.Label]){
                    $height=[Math]::Max(20,(Get-LauncherTextHeight $c $width))
                }elseif($c -is [Windows.Forms.Button] -or $c -is [Windows.Forms.CheckBox]){
                    $padding=if($c -is [Windows.Forms.Button]){8}else{4}
                    $height=[Math]::Max($height,((Get-LauncherTextHeight $c $width)+$padding))
                }
                [pscustomobject]@{Control=$c;X=$entry.X;Width=$width;Height=$height}
            })
            $top=[int]$row.Name+$shift
            foreach($next in $planned){
                foreach($prior in $occupied){
                    if($prior.Left -lt ($next.X+$next.Width) -and $next.X -lt $prior.Right -and $top -lt ($prior.Bottom+5)){
                        $top=$prior.Bottom+5
                    }
                }
            }
            $shift=$top-[int]$row.Name
            foreach($next in $planned){
                $next.Control.SetBounds($next.X,$top,$next.Width,$next.Height)
                $occupied.Add([Drawing.Rectangle]::new($next.X,$top,$next.Width,$next.Height))
                $bottom=[Math]::Max($bottom,($top+$next.Height))
            }
        }
        $Page.AutoScrollMinSize=[Drawing.Size]::new(($canvas+12),($bottom+18))
        $Page.AutoScrollPosition=[Drawing.Point]::new([Math]::Abs($position.X),[Math]::Abs($position.Y))
    } finally {
        $Page.ResumeLayout()
        $script:PageLayoutRunning=$false
    }
}

function Set-LauncherRowToolTip($List,$Item) {
    $pairs=for($i=0;$i -lt $Item.SubItems.Count;$i++){
        '{0}: {1}' -f $List.Columns[$i].Text,$Item.SubItems[$i].Text
    }
    $Item.ToolTipText=$pairs -join [Environment]::NewLine
}

