# Windows 11 Enterprise Eval to Pro Activation

This tool is prepared to be deployed through Intune to allow a user to interactively convert an active trial of Windows 11 Enterprise Eval to Windows 11 Pro.

## Requirements

Before packaging, use the Windows Media Creation Tool to get the latest Windows 11 Pro ISO, and place it at `.\Files\Windows11Pro.iso`

## Branding Changes

The CompanyName key in `Config/config.psd1` allows you to rebrand the dialogs.

## Intune App Configuration

### App information

File: The AppDeployToolkit.intunewin generated from using [the Microsoft Win32 Content Prep Tool](https://github.com/microsoft/microsoft-win32-content-prep-tool)

Description: Perform a conversion from Windows 11 Enterprise Eval to Windows 11 Pro. This conversion process uses the Windows installer, and will require up to (on average) 3 hours to complete.

Publisher: (Your IT Department)

App Version: Left blank for auto versioning

### Program

Installer type: Command line

Install command: `C:\Windows\sysnative\WindowsPowershell\v1.0\powershell.exe -ExecutionPolicy Bypass -File .\Invoke-AppDeployToolkit.ps1`

Uninstall command: `No Uninstall`

Installation time required (mins): 180

Allow available uninstall: No

Install behavior: System

Device restart behavior: App install may force a device restart

### Requirements

Check operating system architecture: No. Allow this app to be installed on all systems. (Note: this may not be desirable due to the use of Sysnative PowerShell. All of our systems were x64, so we didn't worry much about this option.)

Minimum operating system: Windows 11 21H2 (Note: We had freshly installed the latest version of Windows 11 Enterprise Eval, so selected the lowest option to avoid having to think about it.)

### Detection rules

Rules format: Use a custom detection script

Script file: Use the PowerShell script at `.\Files\Detect-Windows11EnterpriseEval.ps1`

Run script as 32-bit process on 64-bit clients: No

Enforce script signature check and run script silently: No

### Assignments

Available for enrolled devices: Add All devices and All users - this allows users to choose when to begin the process.

## Known Issues

- If the prompt to restart is displayed and the user doesn't take action on it within a reasonable timeframe the script exits early, leaving the system ready for the `setup.exe /auto upgrade /finalize` command, but no means for the (non-admin) end user to execute it.
