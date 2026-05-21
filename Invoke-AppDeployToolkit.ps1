<#

.SYNOPSIS
PSAppDeployToolkit - This script performs the installation or uninstallation of an application(s).

.DESCRIPTION
- The script is provided as a template to perform an install, uninstall, or repair of an application(s).
- The script either performs an "Install", "Uninstall", or "Repair" deployment type.
- The install deployment type is broken down into 3 main sections/phases: Pre-Install, Install, and Post-Install.

The script imports the PSAppDeployToolkit module which contains the logic and functions required to install or uninstall an application.

.PARAMETER DeploymentType
The type of deployment to perform.

.PARAMETER DeployMode
Specifies whether the installation should be run in Interactive (shows dialogs), Silent (no dialogs), NonInteractive (dialogs without prompts) mode, or Auto (shows dialogs if a user is logged on, device is not in the OOBE, and there's no running apps to close).

Silent mode is automatically set if it is detected that the process is not user interactive, no users are logged on, the device is in Autopilot mode, or there's specified processes to close that are currently running.

.PARAMETER SuppressRebootPassThru
Suppresses the 3010 return code (requires restart) from being passed back to the parent process (e.g. SCCM) if detected from an installation. If 3010 is passed back to SCCM, a reboot prompt will be triggered.

.PARAMETER TerminalServerMode
Changes to "user install mode" and back to "user execute mode" for installing/uninstalling applications for Remote Desktop Session Hosts/Citrix servers.

.PARAMETER DisableLogging
Disables logging to file for the script.

.EXAMPLE
powershell.exe -File Invoke-AppDeployToolkit.ps1

.EXAMPLE
powershell.exe -File Invoke-AppDeployToolkit.ps1 -DeployMode Silent

.EXAMPLE
powershell.exe -File Invoke-AppDeployToolkit.ps1 -DeploymentType Uninstall

.EXAMPLE
Invoke-AppDeployToolkit.exe -DeploymentType Install -DeployMode Silent

.INPUTS
None. You cannot pipe objects to this script.

.OUTPUTS
None. This script does not generate any output.

.NOTES
Toolkit Exit Code Ranges:
- 60000 - 68999: Reserved for built-in exit codes in Invoke-AppDeployToolkit.ps1, and Invoke-AppDeployToolkit.exe
- 69000 - 69999: Recommended for user customized exit codes in Invoke-AppDeployToolkit.ps1
- 70000 - 79999: Recommended for user customized exit codes in PSAppDeployToolkit.Extensions module.

.LINK
https://psappdeploytoolkit.com

#>

[CmdletBinding()]
param
(
    # Default is 'Install'.
    [Parameter(Mandatory = $false)]
    [ValidateSet('Install', 'Uninstall', 'Repair')]
    [System.String]$DeploymentType,

    # Default is 'Auto'. Don't hard-code this unless required.
    [Parameter(Mandatory = $false)]
    [ValidateSet('Auto', 'Interactive', 'NonInteractive', 'Silent')]
    [System.String]$DeployMode,

    [Parameter(Mandatory = $false)]
    [System.Management.Automation.SwitchParameter]$SuppressRebootPassThru,

    [Parameter(Mandatory = $false)]
    [System.Management.Automation.SwitchParameter]$TerminalServerMode,

    [Parameter(Mandatory = $false)]
    [System.Management.Automation.SwitchParameter]$DisableLogging
)


##================================================
## MARK: Variables
##================================================

# Zero-Config MSI support is provided when "AppName" is null or empty.
# By setting the "AppName" property, Zero-Config MSI will be disabled.
$adtSession = @{
    # App variables.
    AppVendor = ''
    AppName = 'Windows 11 Activation'
    AppVersion = ''
    AppArch = ''
    AppLang = 'EN'
    AppRevision = '01'
    AppSuccessExitCodes = @(0)
    AppRebootExitCodes = @(1641, 3010)
    AppProcessesToClose = @()  # Example: @('excel', @{ Name = 'winword'; Description = 'Microsoft Word' })
    AppScriptVersion = '1.0.0'
    AppScriptDate = '2026-04-17'
    AppScriptAuthor = 'Seth Teichman'
    RequireAdmin = $true

    # Install Titles (Only set here to override defaults set by the toolkit).
    InstallName = ''
    InstallTitle = ''

    # Script variables.
    DeployAppScriptFriendlyName = $MyInvocation.MyCommand.Name
    DeployAppScriptParameters = $PSBoundParameters
    DeployAppScriptVersion = '4.1.8'
}

$helpdeskUrl = ""

function Install-ADTDeployment
{
    [CmdletBinding()]
    param
    (
    )

    ##================================================
    ## MARK: Pre-Install
    ##================================================
    $adtSession.InstallPhase = "Pre-$($adtSession.DeploymentType)"

    ## Show Welcome Message, close processes if specified, allow up to 3 deferrals, verify there is enough disk space to complete the install, and persist the prompt.
    $saiwParams = @{
        AllowDefer = $true
        CheckDiskSpace = $true
        PersistPrompt = $true
        CustomText = $true
    }
    if ($adtSession.AppProcessesToClose.Count -gt 0)
    {
        $saiwParams.Add('CloseProcesses', $adtSession.AppProcessesToClose)
    }
    Show-ADTInstallationWelcome @saiwParams

    $bitlockerKey = ((Get-BitLockerVolume -MountPoint "C:").KeyProtector | Where-Object {$_.KeyProtectorType -eq 'RecoveryPassword'}).RecoveryPassword
    Show-ADTInstallationPrompt -Message "Please write down this BitLocker key - you will need it to recover your files if an error occurs.`n$bitlockerKey" -ButtonRightText 'I have written the key down'

    ## Show Progress Message (with the default message).
    Show-ADTInstallationProgress -StatusMessage "Windows 11 Pro Installation in Progress...`nThe installation may take 2 hours to complete." -StatusMessageDetail "You may continue using your computer at this time, you will be prompted to reboot when the installation is complete."

    ## <Perform Pre-Installation tasks here>


    ##================================================
    ## MARK: Install
    ##================================================
    $adtSession.InstallPhase = $adtSession.DeploymentType
    Write-ADTLogEntry -Message "Starting conversion from Windows 11 Enterprise Eval to Windows 11 Pro..."
    Write-ADTLogEntry -Message "Copying utility files..."
    Copy-Item .\Files\Windows11EnterpriseEvalToProPostOOBE.ps1 C:\IntuneLogs
    Copy-Item .\Files\Windows11EnterpriseEvalToProPostRollback.ps1 C:\IntuneLogs
    Write-ADTLogEntry -Message "Mounting Windows11Pro.iso"
    $pwd = (Get-Location).Path
    $mountResult = Mount-DiskImage -ImagePath "$pwd\Files\Windows11Pro.iso"
    $driveLetter = ($mountResult | Get-Volume).DriveLetter
    Write-ADTLogEntry -Message "Mounted at $driveLetter"
    Write-ADTLogEntry -Message "Setting EditionID, ProductName and CompositionEditionID at HKLM:\Software\Microsoft\Windows NT\CurrentVersion"
    $regPath = "HKLM:\Software\Microsoft\Windows NT\CurrentVersion"
    $regMap = @{
        "CompositionEditionID" = "Enterprise"
        "EditionID" = "Professional"
        "ProductName" = "Windows 10 Pro"
    }
    foreach ($regItem in $regMap.GetEnumerator()) {
        $regKey = $regItem.Key
        $regVal = $regItem.Value
        Write-ADTLogEntry -Message "Writing '$regVal' to $regPath\$regKey"
        Set-ItemProperty -Path $regPath -Name $regKey -Type String -Value $regVal
        $regValRead = (Get-ItemPropertyValue -Path $regPath -Name $regKey)
        Write-ADTLogEntry -Message "Read back $regPath\$regKey - '$regValRead'"
        if ($regValRead -ne $regVal) {
            Write-ADTLogEntry -Message "Registry write did not take! Exiting." -Severity 3
            Show-ADTInstallationPrompt -Message "An error occurred when writing to the registry during pre-install." -ButtonRightText "OK" -NoWait
            Close-ADTSession -ExitCode 60001
        }
    }
    Start-Sleep -Seconds 60
    Write-ADTLogEntry -Message "Running Windows 11 Setup"
    $setupArgs = "/auto upgrade /quiet /eula accept /compat ignorewarning /dynamicupdate disable /copylogs C:\IntuneLogs\Windows11_setup /postoobe $pwd\Files /postrollback $pwd\Files\setuprollback.cmd /skipfinalize"
    $setupFinalizeArgs = "/auto upgrade /finalize"
    $process = Start-Process "${driveLetter}:\setup.exe" -WindowStyle Hidden -ArgumentList $setupArgs -PassThru
    $percentComplete = 0
    while ($percentComplete -ne 100 -and -not $process.HasExited) {
        if (Test-Path 'C:\$Windows.~BT\Sources\Panther\setupact.log') {
            $matchFound = (Get-Content 'C:\$Windows.~BT\Sources\Panther\setupact.log' | Select-String -Pattern "MOUPG  Overall Progress" | Select-Object -Last 1) -match '\[(\d+)%\]'
            if ($matchFound) {
                $percentComplete = $Matches.1
            }
            Show-ADTInstallationProgress -StatusMessage "Windows 11 Pro Installation in Progress...`nThe installation may take 2 hours to complete." -StatusMessageDetail "You may continue using your computer at this time, you will be prompted to reboot when the installation is complete." -StatusBarPercentage $percentComplete
        }
        Start-Sleep -Seconds 1
    }
    while (-not $process.HasExited) {
        Write-ADTLogEntry -Message "Waiting for Setup to exit..."
        Start-Sleep -Seconds 1
    }
    $exitCode = $process.ExitCode
    Write-ADTLogEntry -Message ('Windows 11 Setup exited with code 0x{0:X} ({0})' -f $exitCode)
    if ($exitCode -eq -1047526912) {
        Write-ADTLogEntry -Message "Exit code corresponds to unsupported CPU" -Severity 2
        $response = Show-ADTInstallationPrompt -Message "Windows Setup reports that this computer has an unsupported TPM or CPU. Please contact IT about the issue before continuing." -ButtonLeftText "Abort Setup" -ButtonRightText "Open Helpdesk"
	    switch ($response) {
            "Abort Setup" {
                Write-ADTLogEntry -Message "User Aborted Install" -Severity 2
                Show-ADTInstallationPrompt -Message "Activation Aborted" -ButtonRightText 'OK' -NoWait
                Close-ADTSession -ExitCode 60001
            }
            "Open Helpdesk" {
                Start-ADTProcessAsUser -FilePath "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" -ArgumentList $helpdeskUrl -NoWait
            }
        }
        $response = Show-ADTInstallationPrompt -Message "Click Continue after you have submitted a helpdesk ticket, or click Abort Setup to cancel this process." -ButtonLeftText "Abort Setup" -ButtonRightText "Continue"
	    switch ($response) {
            "Abort Setup" {
                Write-ADTLogEntry -Message "User Aborted Install" -Severity 2
                Show-ADTInstallationPrompt -Message "Activation Aborted" -ButtonRightText 'OK' -NoWait
                Close-ADTSession -ExitCode 60001
            }
            "Continue" {
                Write-ADTLogEntry "Continuing with AllowUpgradesWithUnsupportedTPMOrCPU" -Severity 2
                $regPath = "HKLM:\SYSTEM\Setup\MoSetup"
                $regKey = "AllowUpgradesWithUnsupportedTPMOrCPU"
                $regVal = 1
                Write-ADTLogEntry -Message "Setting $regPath\$regKey to $regVal"
                Set-ItemProperty -Path $regPath -Name $regKey -Type Dword -Value $regVal
                Show-ADTInstallationProgress -StatusMessage "Windows 11 Pro Installation in Progress...`nThe installation may take 2 hours to complete." -StatusMessageDetail "You may continue using your computer at this time, you will be prompted to reboot when the installation is complete."
                Start-Sleep -Seconds 60
                $regValRead = (Get-ItemPropertyValue -Path $regPath -Name $regKey)
                Write-ADTLogEntry -Message "Read back $regPath\$regKey - $regValRead"
                if ($regValRead -ne $regVal) {
                    Write-ADTLogEntry -Message "Registry write did not take! Exiting."
                    Show-ADTInstallationPrompt -Message "An error occurred when writing to the registry during Install" -ButtonRightText "OK" -NoWait
                    Close-ADTSession -ExitCode 60001
                }
                Write-ADTLogEntry -Message "Rerunning Windows 11 Setup"
                $percentComplete = 0
                while ($percentComplete -ne 100 -and -not $process.HasExited) {
                    if (Test-Path 'C:\$Windows.~BT\Sources\Panther\setupact.log') {
                        $matchFound = (Get-Content 'C:\$Windows.~BT\Sources\Panther\setupact.log' | Select-String -Pattern "MOUPG  Overall Progress" | Select-Object -Last 1) -match '\[(\d+)%\]'
                        if ($matchFound) {
                            $percentComplete = $Matches.1
                        }
                        Show-ADTInstallationProgress -StatusMessage "Windows 11 Pro Installation in Progress...`nThe installation may take 2 hours to complete." -StatusMessageDetail "You may continue using your computer at this time, you will be prompted to reboot when the installation is complete." -StatusBarPercentage $percentComplete
                    }
                    Start-Sleep -Seconds 1
                }
                while (-not $process.HasExited) {
                    Write-ADTLogEntry -Message "Waiting for Setup to exit..."
                    Start-Sleep -Seconds 1
                }
                Write-ADTLogEntry -Message ('Windows 11 Setup exited with code 0x{0:X} ({0})' -f $exitCode)
                if (($exitCode -eq 0) -or ($exitCode -eq 0xBC2)) { # 0 = Success, 0xBC2 = Success, Reboot Required
                    Show-ADTInstallationPrompt -Message "Windows is ready to install. After pressing Continue, you will be unable to use your system until installation completes." -ButtonRightText "Continue"
                    $process = Start-Process "${driveLetter}:\setup.exe" -WindowStyle Hidden -ArgumentList $setupFinalizeArgs -PassThru -Wait
                } else {
                    Show-ADTInstallationPrompt -Message ('Windows Setup exited with non-success status 0x{0:X} ({0}). Please write this code down and open a Helpdesk ticket.' -f $exitCode) -ButtonRightText "Open Helpdesk"
                    Start-ADTProcessAsUser -FilePath "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" -ArgumentList $helpdeskUrl -NoWait
                }
            }
        }
    } elseif (($exitCode -eq 0) -or ($exitCode -eq 0xBC2)) { # 0 = Success, 0xBC2 = Success, Reboot Required
        Show-ADTInstallationPrompt -Message "Windows is ready to install. After pressing Continue, you will be unable to use your system until installation completes." -ButtonRightText "Continue"
        $process = Start-Process "${driveLetter}:\setup.exe" -WindowStyle Hidden -ArgumentList $setupFinalizeArgs -PassThru -Wait
        $exitCode = $process.ExitCode
        Write-ADTLogEntry -Message ('Windows 11 Setup exited with code 0x{0:X} ({0})' -f $exitCode)
    } else {
        Show-ADTInstallationPrompt -Message ('Windows Setup exited with non-success status 0x{0:X} ({0}). Please write this code down and open a Helpdesk ticket.' -f $exitCode) -ButtonRightText "Open Helpdesk"
        Start-ADTProcessAsUser -FilePath "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" -ArgumentList $helpdeskUrl -NoWait
    }

    ##================================================
    ## MARK: Post-Install
    ##================================================
    $adtSession.InstallPhase = "Post-$($adtSession.DeploymentType)"

    ## <Perform Post-Installation tasks here>

}

function Uninstall-ADTDeployment
{
    [CmdletBinding()]
    param
    (
    )

    ##================================================
    ## MARK: Pre-Uninstall
    ##================================================
    $adtSession.InstallPhase = "Pre-$($adtSession.DeploymentType)"

    ## If there are processes to close, show Welcome Message with a 60 second countdown before automatically closing.
    if ($adtSession.AppProcessesToClose.Count -gt 0)
    {
        Show-ADTInstallationWelcome -CloseProcesses $adtSession.AppProcessesToClose -CloseProcessesCountdown 60
    }

    ## Show Progress Message (with the default message).
    Show-ADTInstallationProgress

    ## <Perform Pre-Uninstallation tasks here>


    ##================================================
    ## MARK: Uninstall
    ##================================================
    $adtSession.InstallPhase = $adtSession.DeploymentType

    ## Handle Zero-Config MSI uninstallations.
    if ($adtSession.UseDefaultMsi)
    {
        $ExecuteDefaultMSISplat = @{ Action = $adtSession.DeploymentType; FilePath = $adtSession.DefaultMsiFile }
        if ($adtSession.DefaultMstFile)
        {
            $ExecuteDefaultMSISplat.Add('Transforms', $adtSession.DefaultMstFile)
        }
        Start-ADTMsiProcess @ExecuteDefaultMSISplat
    }

    ## <Perform Uninstallation tasks here>


    ##================================================
    ## MARK: Post-Uninstallation
    ##================================================
    $adtSession.InstallPhase = "Post-$($adtSession.DeploymentType)"

    ## <Perform Post-Uninstallation tasks here>
}

function Repair-ADTDeployment
{
    [CmdletBinding()]
    param
    (
    )

    ##================================================
    ## MARK: Pre-Repair
    ##================================================
    $adtSession.InstallPhase = "Pre-$($adtSession.DeploymentType)"

    ## If there are processes to close, show Welcome Message with a 60 second countdown before automatically closing.
    if ($adtSession.AppProcessesToClose.Count -gt 0)
    {
        Show-ADTInstallationWelcome -CloseProcesses $adtSession.AppProcessesToClose -CloseProcessesCountdown 60
    }

    ## Show Progress Message (with the default message).
    Show-ADTInstallationProgress

    ## <Perform Pre-Repair tasks here>


    ##================================================
    ## MARK: Repair
    ##================================================
    $adtSession.InstallPhase = $adtSession.DeploymentType

    ## Handle Zero-Config MSI repairs.
    if ($adtSession.UseDefaultMsi)
    {
        $ExecuteDefaultMSISplat = @{ Action = $adtSession.DeploymentType; FilePath = $adtSession.DefaultMsiFile }
        if ($adtSession.DefaultMstFile)
        {
            $ExecuteDefaultMSISplat.Add('Transforms', $adtSession.DefaultMstFile)
        }
        Start-ADTMsiProcess @ExecuteDefaultMSISplat
    }

    ## <Perform Repair tasks here>


    ##================================================
    ## MARK: Post-Repair
    ##================================================
    $adtSession.InstallPhase = "Post-$($adtSession.DeploymentType)"

    ## <Perform Post-Repair tasks here>
}


##================================================
## MARK: Initialization
##================================================

# Set strict error handling across entire operation.
$ErrorActionPreference = [System.Management.Automation.ActionPreference]::Stop
$ProgressPreference = [System.Management.Automation.ActionPreference]::SilentlyContinue
Set-StrictMode -Version 1

# Import the module and instantiate a new session.
try
{
    # Import the module locally if available, otherwise try to find it from PSModulePath.
    if (Test-Path -LiteralPath "$PSScriptRoot\PSAppDeployToolkit\PSAppDeployToolkit.psd1" -PathType Leaf)
    {
        Get-ChildItem -LiteralPath "$PSScriptRoot\PSAppDeployToolkit" -Recurse -File | Unblock-File -ErrorAction Ignore
        Import-Module -FullyQualifiedName @{ ModuleName = "$PSScriptRoot\PSAppDeployToolkit\PSAppDeployToolkit.psd1"; Guid = '8c3c366b-8606-4576-9f2d-4051144f7ca2'; ModuleVersion = '4.1.8' } -Force
    }
    else
    {
        Import-Module -FullyQualifiedName @{ ModuleName = 'PSAppDeployToolkit'; Guid = '8c3c366b-8606-4576-9f2d-4051144f7ca2'; ModuleVersion = '4.1.8' } -Force
    }

    # Open a new deployment session, replacing $adtSession with a DeploymentSession.
    $iadtParams = Get-ADTBoundParametersAndDefaultValues -Invocation $MyInvocation
    $adtSession = Remove-ADTHashtableNullOrEmptyValues -Hashtable $adtSession
    $adtSession = Open-ADTSession @adtSession @iadtParams -PassThru
}
catch
{
    $Host.UI.WriteErrorLine((Out-String -InputObject $_ -Width ([System.Int32]::MaxValue)))
    exit 60008
}


##================================================
## MARK: Invocation
##================================================

# Commence the actual deployment operation.
try
{
    # Import any found extensions before proceeding with the deployment.
    Get-ChildItem -LiteralPath $PSScriptRoot -Directory | & {
        process
        {
            if ($_.Name -match 'PSAppDeployToolkit\..+$')
            {
                Get-ChildItem -LiteralPath $_.FullName -Recurse -File | Unblock-File -ErrorAction Ignore
                Import-Module -Name $_.FullName -Force
            }
        }
    }

    # Invoke the deployment and close out the session.
    & "$($adtSession.DeploymentType)-ADTDeployment"
    Close-ADTSession
}
catch
{
    # An unhandled error has been caught.
    $mainErrorMessage = "An unhandled error within [$($MyInvocation.MyCommand.Name)] has occurred.`n$(Resolve-ADTErrorRecord -ErrorRecord $_)"
    Write-ADTLogEntry -Message $mainErrorMessage -Severity 3

    ## Error details hidden from the user by default. Show a simple dialog with full stack trace:
    # Show-ADTDialogBox -Text $mainErrorMessage -Icon Stop -NoWait

    ## Or, a themed dialog with basic error message:
    # Show-ADTInstallationPrompt -Message "$($adtSession.DeploymentType) failed at line $($_.InvocationInfo.ScriptLineNumber), char $($_.InvocationInfo.OffsetInLine):`n$($_.InvocationInfo.Line.Trim())`n`nMessage:`n$($_.Exception.Message)" -ButtonRightText OK -Icon Error -NoWait

    Close-ADTSession -ExitCode 60001
}
