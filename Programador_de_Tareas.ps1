# ============================================================
# FORZAR EJECUCIÓN COMO ADMINISTRADOR
# ============================================================
#$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
#if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
#    $Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
#    Start-Process powershell.exe -ArgumentList $Arguments -Verb RunAs
#    exit
#}
#powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process powershell -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File \"C:\Script\Programador_de_Tareas.ps1\"' -Verb RunAs"
# ==============================================================================
# CONFIGURACIÓN DE LA TAREA: Mantenimiento_Anual (Al iniciar el Sistema Operativo)
# ==============================================================================

# 1. Definir la acción: Ejecutar el script sin cargar perfiles pesados y oculto
$Action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -File C:\Script\Gestion_Usuarios.ps1"

# 2. Definir el disparador: Al iniciar el sistema operativo (AtStartup)
$Trigger = New-ScheduledTaskTrigger -AtStartup

# 3. Configuraciones avanzadas de comportamiento
$Settings = New-ScheduledTaskSettingsSet
$Settings.AllowStartIfOnBatteries = $true
$Settings.DontStopIfGoingOnBatteries = $true
$Settings.WakeToRun = $true

# 4. Registrar la tarea como SYSTEM (Se ejecuta antes de que ningún usuario inicie sesión)
Register-ScheduledTask -TaskName "Mantenimiento_Anual" -Action $Action -Trigger $Trigger -User "SYSTEM" -RunLevel Highest -Settings $Settings -Force

Write-Host "[ÉXITO] Tarea configurada para ejecutarse al iniciar el sistema operativo." -ForegroundColor Green

# --- TAREA 2: Agente OCS ---
$Action3 = New-ScheduledTaskAction -Execute "C:\Program Files\OCS Inventory Agent\OCSInventory.exe" -Argument "/NP /FORCE"
Register-ScheduledTask -TaskName "Ejecutar_OCS_Al_Inicio" -Action $Action3 -Trigger (New-ScheduledTaskTrigger -AtLogOn) -User "SYSTEM" -RunLevel Highest -Force

Write-Host "Todas las tareas han sido programadas." -ForegroundColor Cyan

# 4. Iniciar el proceso ejecutando el Programador de Tareas local
if (Test-Path "C:\Script\Programador_de_Tareas.ps1") {
    Write-Host "Tarea Completada" -ForegroundColor Cyan
    
}
Write-Host "`n==================================================" -ForegroundColor Green
Write-Host "              PROGRAMADOR DE TAREAS FUE ACTIVADO" -ForegroundColor Green
Write-Host "==================================================" -ForegroundColor Green

Start-Sleep -Seconds 5