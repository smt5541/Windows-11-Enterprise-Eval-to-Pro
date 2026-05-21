Start-Transcript -Append -Path "C:\IntuneLogs\Windows11EnterpriseEvalToPro.ps1.log" -IncludeInvocationHeader
Write-Output "Windows 11 Setup executed PostRollback - conversion failure"
Remove-Item "C:\IntuneLogs\Windows11EnterpriseEvalToProPostOOBE.ps1" -Force
Remove-Item "C:\IntuneLogs\Windows11EnterpriseEvalToProPostRollback.ps1" -Force
Stop-Transcript