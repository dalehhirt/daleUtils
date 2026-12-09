<#
.DESCRIPTION
  PowerShell Profile file.
.EXAMPLE
# Open a powershell terminal and run the following code.  Copy this file into that file.
code $profile.CurrentUserAllHosts
#>


#-------------------------
# Functions
#-------------------------
function Initialize-Logging() {
  Set-PSFConfig -Name PSFramework.Message.Style.Prefix -Value $true
  Set-PSFConfig -Name PSFramework.Message.Style.Prefix.Host -Value ">>>"
  Set-PSFConfig -Name PSFramework.Message.Style.Prefix.Verbose -Value ">>>"
  Set-PSFConfig -Name PSFramework.Message.Info.Color -Value "Green"
  Set-PSFConfig -Name PSFramework.Message.Style.FunctionName -Value $true
  $defaultTimeFormat = "yyyy'-'MM'-'dd'T'HH':'mm':'sszzzz"
  Set-PSFConfig -Name PSFramework.Message.Style.TimeFormat -Value $defaultTimeFormat
}

function Get-CallerFunctionName() {
  $callerFrame = Get-PSCallStack | Select-Object -Skip 2 -First 1

  if ($callerFrame -and -not [string]::IsNullOrWhiteSpace($callerFrame.Command)) {
    return $callerFrame.Command
  }

  return 'profile'
}

function log() {
  $callerFunctionName = Get-CallerFunctionName
  Write-PSFMessage -Level Host -Message "$args" -Target $env:COMPUTERNAME -FunctionName $callerFunctionName
}

function log-error() {
  [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseApprovedVerbs', '', Justification = 'Log error is more accurate')]
  param()

  $callerFunctionName = Get-CallerFunctionName
  Write-PSFMessage -Level Error -Message "$args" -Target $env:COMPUTERNAME -FunctionName $callerFunctionName
}

function log-verbose() {
  [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseApprovedVerbs', '', Justification = 'Log verbose is more accurate')]
  param()

  $callerFunctionName = Get-CallerFunctionName
  Write-PSFMessage -Level Verbose -Message "$args" -Target $env:COMPUTERNAME -FunctionName $callerFunctionName
}

Initialize-Logging

function Add-EnvPath () {
  param($path)
  $paths = $env:path -split ";"

  if (!(Test-Path $path)) {
    log "$Path does not exist.  Not adding to `$env:path."
    return
  }

  if ($paths -contains $path) {
    log "`$env:path already contains $path"
    return
  }

  log "Adding to `$env:path: $path"
  $env:path += ";$path"

}

# Each instance of Powershell gets its own stack name
function foreach-directory() {
  [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseApprovedVerbs', '', Justification = 'Foreach-directory is more accurate than using an approved verb')]
  param ($scriptBlock)
  $ForeachDirectoryStackName = (New-Guid).ToString()
  Get-ChildItem -path . -Directory | ForEach-Object {
    try {
      # Code that might throw an error
      Push-Location -Path $_ -StackName $ForeachDirectoryStackName
      log "In " $_.FullName
      &$scriptBlock
    }
    finally {
      Pop-Location -StackName $ForeachDirectoryStackName
    }
  }
}

function Create-terraform() {
  [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseApprovedVerbs', '', Justification = 'Create-terraform is retained for compatibility')]
  param($moduleName = "")

  if ("" -ne $moduleName) {
    mkdir $moduleName
    Push-Location $moduleName
  }

  write-output @"
# This is a minimal main.tf

# ---------------------
# Local Variables
# ---------------------
locals {
}

# ---------------------
# Resources
# ---------------------
"@ | Out-File -FilePath .\main.tf -Force
  write-output @"
# This is a minimal variables.tf

# ---------------------
# Module Variables
# ---------------------
variable "name" {
  type        = string
  description = "The name of the Azure resource."
}

variable "resource_group_name" {
  type        = string
  description = "The name of the resource group to create the Azure Resource in."
}

variable "location" {
  type        = string
  description = "The location of the Azure resource."
}

variable "tags" {
  type        = map(string)
  description = "Tags to be applied to the Azure resource"
  default     = {}
}

"@ | Out-File -FilePath .\variables.tf -Force
  
  write-output @"
# This is a minimal outputs.tf

output "id" {
  description = "The ID of the Azure resource."
  value       = <resource>.id
}

output "name" {
  value = <resource>.name
}

"@ | Out-File -FilePath .\outputs.tf -Force

  if ("" -ne $moduleName) {
    Pop-Location
  }
}

function Format-Terraform {
  [CmdletBinding()]
  param (
    # Specifies a path to one or more locations.
    [Parameter(Mandatory = $true,
      Position = 0,
      ParameterSetName = "Path",
      ValueFromPipeline = $true,
      ValueFromPipelineByPropertyName = $true,
      HelpMessage = "Path to one or more locations.")]
    [Alias("PSPath")]
    [ValidateNotNullOrEmpty()]
    [string[]]
    $Path
  )
  
  begin {
    $stackName = "terraform-fmt-$(New-Guid)"
  }
  
  process {
    foreach ($currentPath in $Path) {
      <# $currentPath is the current item #>
      if (!(Test-Path $currentPath)) {
        Write-Error "$CurrentPath does not exist!"
        return
      }

      try {
        Push-Location -Path $Path -StackName $stackName
        terraform fmt --recursive
      }
      catch {
        # Display the primary exception message
        log "An error occurred:" "$($_.Exception.Message)" 

        # Display the full error object for detailed logging
        log "Full Error Details: $_"
      }
      finally {
        Pop-Location -StackName $stackName
      }
    }    
  }
  
  end {
    
  }
}

function Invoke-LoopCommand {
  [CmdletBinding()]
  param (
    $scriptBlock,
    $retryTimeoutInSeconds = 20,
    [switch]$DontClearScreen
  )
  
  begin {
    
  }
  
  process {
    while ($true) {
      if (!$DontClearScreen) {
        Clear-Host
        log "Cleared Screen."
      }
      try {
        log "Running $scriptBlock"
        & $scriptBlock
      }
      catch {
        # Display the primary exception message
        log "An error occurred:" "$($_.Exception.Message)" 

        # Display the full error object for detailed logging
        log "Full Error Details: $_"
      }
      finally {
        log "Waiting $retryTimeoutInSeconds..."
        log "Press Ctrl+C to stop looping"
        Start-Sleep -Seconds $retryTimeoutInSeconds
      }
    }
  }
  
  end {
    
  }
}

function Using-Object() {
  <#
    .DESCRIPTION
    Allows for disposal of objects
    .EXAMPLE
    Using-Object ($sw = [System.IO.StreamWriter]::new("some file.txt")) {
      $sw.WriteLine('some text')
    }
    #>
  [CmdletBinding()]
  [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseApprovedVerbs', '', Justification = 'Using statement for disposable objects')]
  param (
    [Parameter(Mandatory = $true)]
    [AllowEmptyString()]
    [AllowEmptyCollection()]
    [AllowNull()]
    [Object]
    $InputObject,
    [Parameter(Mandatory = $true)]
    [scriptblock]
    $ScriptBlock
  )

  try {
    . $ScriptBlock
  }
  finally {
    if ($null -ne $InputObject -and $InputObject -is [System.IDisposable]) {
      $InputObject.Dispose()
    }
  }
}

function pd() {
  if ($args.Count) {
    $location = $args[0]
    if (Test-Path $location -ErrorAction SilentlyContinue) {
      Push-Location $location
    }
    else {
      Write-Error "No such location: $location"
    }
  }
  else {
    Pop-Location
  }
}

function New-TabsForDirectory() {
  Get-ChildItem -Directory | ForEach-Object {
    $tabName = $_.Name
    $tabPath = $_.FullName
    log "Opening new tab for $tabName at $tabPath"
    wt -w 0 -d $tabPath
  }
}

function prompt {

  $host.ui.RawUI.WindowTitle = "Current Folder: $pwd"
  $CmdPromptUser = [Security.Principal.WindowsIdentity]::GetCurrent();
  $IsAdmin = (New-Object Security.Principal.WindowsPrincipal ([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltinRole]::Administrator)

  Write-Host ""
  Write-Host "`u{1F9D9} $($CmdPromptUser.Name.split("\")[1]) " -ForegroundColor Green -NoNewline
  Write-host ($(if ($IsAdmin) { '(as admin) ' } else { '' })) -ForegroundColor Red -NoNewLine
  Write-Host "on `u{1F4BB}" $env:COMPUTERNAME"."$env:USERDNSDOMAIN

  Write-Host "`u{1F4C1} $pwd"  -ForegroundColor Yellow 
    
  $defaultPrompt = " `u{25B6}"
  $now = "$([DateTime]::now.ToString("yyyy-MM-dd HH:mm:ss"))"

  $GitPromptSettings.DefaultPromptPath = ''
  $GitPromptSettings.DefaultPromptPrefix.Text = $now
  $GitPromptSettings.DefaultPromptSuffix = $defaultPrompt
  $GitPromptSettings.DefaultPromptPrefix.ForegroundColor = [ConsoleColor]::Magenta
    
  # Have posh-git display its default prompt
  $prompt = & $GitPromptScriptBlock
  if ($prompt) { return "$prompt " }
  else { return "$now $defaultPrompt " }
}

#-------------------------
# Main
#-------------------------
log "Loading $PSCommandPath"

Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\acli"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\atlassian"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\azcli\bin"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\bicep"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\git\cmd"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\gitextensions"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\github\bin"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\go\bin"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\Graphviz\bin"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\gzip"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\node"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\python"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\ripgrep"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\sqlcmd"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\sysinternals"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\terraform"
Add-EnvPath "$($env:USERPROFILE)\OneDrive - Mavis Tire\Documents\tools\windirstat"

if ($null -ne (get-module -Name Posh-Git -ListAvailable -ErrorAction SilentlyContinue)) {
  log "Loading posh-git"
  Import-Module posh-git
}

# We do this because portable git might be redirected to the wrong .gitconfig
if ($env:HOME -ne $env:USERPROFILE) {
  log "Resetting `$env:HOME from $($env:home) to $($env:USERPROFILE)"
  $env:HOME = $env:USERPROFILE
}

