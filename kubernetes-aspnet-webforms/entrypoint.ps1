$webConfigPath = 'C:\inetpub\wwwroot\Web.config'
$webConfig = [xml](Get-Content $webConfigPath)

foreach($appSetting in $webConfig.configuration.appSettings.add) {
    $value = [Environment]::GetEnvironmentVariable($appSetting.key)
    if ($value) {
        $appSetting.value = $value
    }
}

foreach($connectionString in $webConfig.configuration.connectionStrings.add) {
    $value = [Environment]::GetEnvironmentVariable($connectionString.name)
    if ($value) {
        $connectionString.connectionString = $value
    }
}

$webConfig.configuration.'system.web'.compilation.RemoveAttribute('debug')

$value = [Environment]::GetEnvironmentVariable('AUTHENTICATION_FORMS_NAME')
if ($value) {
    $webConfig.configuration.'system.web'.authentication.forms.SetAttribute('name', $value)
}

$value = [Environment]::GetEnvironmentVariable('AUTHENTICATION_FORMS_DOMAIN')
if ($value) {
    $webConfig.configuration.'system.web'.authentication.forms.SetAttribute('domain', $value)
}

$webConfig.Save($webConfigPath)

/ServiceMonitor.exe w3svc
