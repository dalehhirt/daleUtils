#Requires -Modules PSFramework
<#
.Description
This script takes a script and turns it into a snippet.
.NOTES
Requires PSFramework to be installed
#>
[CmdletBinding(SupportsShouldProcess=$true)]
param(
  $scriptToUpdate
)
begin {

  #region Logging Code  

  $start = get-date

  # TODO: Set the script name to this script
  $script:_ScriptName = 'ScriptToSnippet'
  
  $ErrorActionPreference = 'Stop'

  function Initialize-Logging() {
    Set-PSFConfig -Name PSFramework.Message.Style.Prefix -Value $true
    Set-PSFConfig -Name PSFramework.Message.Style.Prefix.Host -Value ">>> "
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

    return $script:_ScriptName
  }

  function log() {
    $callerFunctionName = Get-CallerFunctionName
    Write-PSFMessage -Level Host -Message "$args" -Target $env:COMPUTERNAME -FunctionName $callerFunctionName
  }
  
  function log-error() {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseApprovedVerbs', '', Justification='Log error is more accurate')]
    param()
  
    $callerFunctionName = Get-CallerFunctionName
    Write-PSFMessage -Level Error -Message "$args" -Target $env:COMPUTERNAME -FunctionName $callerFunctionName
  }
  
  function log-verbose() {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseApprovedVerbs', '', Justification='Log verbose is more accurate')]
    param()

    $callerFunctionName = Get-CallerFunctionName
    Write-PSFMessage -Level Verbose -Message "$args" -Target $env:COMPUTERNAME -FunctionName $callerFunctionName
  }
  
  Initialize-Logging

  #endregion

  #region Initialize Script

  log "Starting" $script:_ScriptName

  #endregion
}
process {
  if (Test-Path $scriptToUpdate) {
    log "Exporting $scriptToUpdate"
    get-content $scriptToUpdate | ForEach-Object {
      $line = $_
      """$((($line -replace '\\', '\\')-replace '\$', '\\$') -replace '"', '\"')"","
    }
  }
  else {
    log "$scriptToUpdate does not exist."
  }
}
end {
  #region Cleanup logging
  $end = get-date
  log "Finished" (($end - $start).ToString("hh\h\:mm\m\:ss\s"))

  # This makes sure we wait for any lingering messages
  Wait-PSFMessage

  #endregion
}