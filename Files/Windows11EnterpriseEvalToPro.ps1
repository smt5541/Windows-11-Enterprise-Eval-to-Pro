Start-Transcript -Append -Path "C:\IntuneLogs\Windows11EnterpriseEvalToPro.ps1.log" -IncludeInvocationHeader
Write-Output "Starting conversion from Windows 11 Enterprise Eval to Windows 11 Pro..."
Write-Output "Copying utility files..."
Copy-Item .\Windows11EnterpriseEvalToProPostOOBE.ps1 C:\IntuneLogs
Copy-Item .\Windows11EnterpriseEvalToProPostRollback.ps1 C:\IntuneLogs
Write-Output "Mounting Windows11Pro.iso"
$pwd = (Get-Location).Path
$mountResult = Mount-DiskImage -ImagePath "$pwd\Windows11Pro.iso"
$driveLetter = ($mountResult | Get-Volume).DriveLetter
Write-Output "Mounted at $driveLetter"
Write-Output "Setting EditionID, ProductName and CompositionEditionID at HKLM:\Software\Microsoft\Windows NT\CurrentVersion"
$regPath = "HKLM:\Software\Microsoft\Windows NT\CurrentVersion"
$regMap = @{
    "CompositionEditionID" = "Enterprise"
    "EditionID" = "Professional"
    "ProductName" = "Windows 10 Pro"
}
foreach ($regItem in $regMap.GetEnumerator()) {
    $regKey = $regItem.Key
    $regVal = $regItem.Value
    Write-Output "Writing '$regVal' to $regPath\$regKey"
    Set-ItemProperty -Path $regPath -Name $regKey -Type String -Value $regVal
    $regValRead = (Get-ItemPropertyValue -Path $regPath -Name $regKey)
    Write-Output "Read back $regPath\$regKey - '$regValRead'"
    if ($regValRead -ne $regVal) {
        Write-Output "Registry write did not take! Exiting."
        Exit 1
    }
}
Write-Output "Running Windows 11 Setup"
$process = Start-Process "${driveLetter}:\setup.exe" -WindowStyle Hidden -ArgumentList "/auto upgrade /quiet /eula accept /compat ignorewarning /dynamicupdate disable /copylogs C:\IntuneLogs\Windows11_setup.exe.log /postoobe $pwd /postrollback $pwd\setuprollback.cmd" -PassThru -Wait
$exitCode = $process.ExitCode
Write-Output ('Windows 11 Setup exited with code 0x{0:X} ({0})' -f $exitCode)
if ($exitCode -eq -1047526912) {
    Write-Output "Exit code corresponds to unsupported CPU"
    $regPath = "HKLM:\SYSTEM\Setup\MoSetup"
    $regKey = "AllowUpgradesWithUnsupportedTPMOrCPU"
    $regVal = 1
    Write-Output "Setting $regPath\$regKey to $regVal"
    Set-ItemProperty -Path $regPath -Name $regKey -Type Dword -Value $regVal
    $regValRead = (Get-ItemPropertyValue -Path $regPath -Name $regKey)
    Write-Output "Read back $regPath\$regKey - $regValRead"
    if ($regValRead -ne $regVal) {
        Write-Output "Registry write did not take! Exiting."
        Exit 1
    }
    New-Item -Path "C:\IntuneLogs\AllowUpgradesWithUnsupportedTPMOrCPU_is_set" -ItemType File
    Write-Output "Rerunning Windows 11 Setup"
    $process = Start-Process "${driveLetter}:\setup.exe" -WindowStyle Hidden -ArgumentList "/auto upgrade /eula accept /compat ignorewarning /dynamicupdate disable /copylogs C:\IntuneLogs\Windows11_setup.exe.log /postoobe $pwd /postrollback $pwd\setuprollback.cmd" -PassThru -Wait
    $exitCode = $process.ExitCode
    Write-Output ('Windows 11 Setup exited with code 0x{0:X} ({0})' -f $exitCode)
}