Start-Transcript -Append -Path "C:\IntuneLogs\Windows11EnterpriseEvalToPro.ps1.log" -IncludeInvocationHeader
$edition = (Get-ComputerInfo).WindowsEditionId
if ($edition -eq "EnterpriseEval") {
    Write-Output "Windows 11 EnterpriseEval Detected!"
    Exit 1
}
Write-Output "Windows 11 reports edition $edition"
Exit 0