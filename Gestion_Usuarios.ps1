# ==============================================================================
# CONFIGURACIÓN DE ENERGÍA TEMPORAL (SOLO ACTIVA EN JUNIO)
# ==============================================================================
$MesActual = (Get-Date).Month
$DiaActual = (Get-Date).Day

if ($MesActual -eq 6 $DiaActual -ne 20) {
    Write-Host "[CALENDARIO] Detectado mes de Junio dia 20. Aplicando blindaje de energía..." -ForegroundColor Cyan
<#
    # [NUEVO] OBLIGAR A QUE NO SE SUSPENDA AL BAJAR LA PANTALLA
    # (0 = No hacer nada / 1 = Suspender / 2 = Hibernar / 3 = Apagar)
    powercfg /SETDCVALUEINDEX SCHEME_CURRENT SUB_BUTTONS LIDCLOSE 0  # Usando Batería
    powercfg /SETACVALUEINDEX SCHEME_CURRENT SUB_BUTTONS LIDCLOSE 0  # Enchufado a la Corriente
#>
    # 1. Despertar con batería o corriente
    powercfg /SETDCVALUEINDEX SCHEME_CURRENT SUB_SLEEP ALLOWWAKETIMERS 1
    powercfg /SETACVALUEINDEX SCHEME_CURRENT SUB_SLEEP ALLOWWAKETIMERS 1

    # 2. Desactivar inicio rápido para asegurar arranques limpios tras un Shutdown
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power" -Name "HiberbootEnabled" -Value 0
} else {
    Write-Host "[CALENDARIO] Fuera del periodo de exámenes (Junio). Omitiendo ajustes de energía." -ForegroundColor Gray
}

# FILTRO CRÍTICO: Si no es 25 de Junio, abortar la ejecución inmediatamente
if ($MesActual -ne 6 -or $DiaActual -ne 25) {
    Exit
}
powershell -ExecutionPolicy Bypass -Command "Start-Process powershell -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File 'C:\Script\Gestion_Usuarios.ps1' -Verb RunAs"
#===================================================================
# Seguridad 
#===================================================================
# Comando de seguridad para verificar el estado de la pantalla/tapa
$PantallaActiva = (Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorBasicDisplayParams).Active

if ($PantallaActiva -contains $false) {
    Write-Host "[SEGURIDAD] Detectado: La tapa está BAJADA (o la pantalla está apagada)." -ForegroundColor Yellow
    $EstadoTapa = "Bajada"
} else {
    Write-Host "[SEGURIDAD] Detectado: La tapa está SUBIDA (pantalla principal activa)." -ForegroundColor Green
    $EstadoTapa = "Subida"
}

#-- Inicio del Codigo
# 1. Variables Dinámicas de Ciclo (Cálculo automático de años)
$anoMuAnterior     = (Get-Date).AddYears(-1).ToString("yy") # Admin25
$anoAnterior       = (Get-Date).AddYears(0).ToString("yy")
$anoSiguiente      = (Get-Date).AddYears(1).ToString("yy")
$ultimoDigito      = $anoSiguiente.Substring($anoSiguiente.Length - 1)
$PassSiguiente     = "P@ssw0r$ultimoDigito"
$usuarioMuAnterior = "Admin$anoMuAnterior "
$usuarioAnterior   = "Admin$anoAnterior"
$nuevoUsuario      = "Admin$anoSiguiente"
$ArchivoTestigo    = "C:\Script\reinicio_completado.txt"

# Declaración de la función de logs para evitar errores de ejecución
function Escribir-Log ($Mensaje, $Tipo = "INFO") {
    $Colores = @{"INFO"="Cyan"; "WARNING"="Yellow"; "ERROR"="Red"}
    Write-Host "[$Tipo] $Mensaje" -ForegroundColor $Colores[$Tipo]
}

Write-Host "==================================================" -ForegroundColor Yellow
Write-Host "  INICIANDO LIMPIEZA DE CUENTAS Y CONFIGURACIÓN" -ForegroundColor Yellow
Write-Host "==================================================" -ForegroundColor Yellow

# 2. SECCIÓN DE BORRADO DE USUARIOS GENÉRICOS (No Administrativos)
$usuariosSist = Get-LocalUser
foreach ($user in $usuariosSist) {
    if ($user.Name -notlike "Admin*" -and $user.Name -eq "usuario" -and $user.Enabled -eq $true) {
        try {
            $perfil = Get-CimInstance -Class Win32_UserProfile | Where-Object { $_.LocalPath -like "*\$($user.Name)" }
            if ($perfil) { $perfil | Remove-CimInstance -ErrorAction SilentlyContinue }
            Remove-LocalUser -Name $user.Name -ErrorAction SilentlyContinue
            Write-Host "Usuario genérico '$($user.Name)' eliminado." -ForegroundColor Yellow
        } catch {
            Write-Host "No se pudo eliminar el usuario '$($user.Name)'." -ForegroundColor Red
        }
    } else {
        Write-Host "Protegiendo cuenta: $($user.Name)" -ForegroundColor Green
    }
}

# 3. CREAR NUEVO USUARIO ADMINISTRADOR DEL CICLO
if (-not (Get-LocalUser -Name $nuevoUsuario -ErrorAction SilentlyContinue)) {
    net user $nuevoUsuario $PassSiguiente /add /passwordchg:no
    net localgroup administradores $nuevoUsuario /add
    Write-Host "Usuario $nuevoUsuario creado correctamente." -ForegroundColor Green
}

# 4. ELIMINACIÓN DEL ADMIN DEL CICLO ANTERIOR O MUY ANTERIOR Y SU CARPETA
if (Get-LocalUser -Name $usuarioMuAnterior -ErrorAction SilentlyContinue) {
    Remove-LocalUser -Name $usuarioMuAnterior -ErrorAction SilentlyContinue
    $rutaCarpetaAnterior = "C:\Users\$usuarioMuAnterior"
    
    $perfilAnterior = Get-CimInstance -Class Win32_UserProfile | Where-Object { $_.LocalPath -like "*\$usuarioMuAnterior" }
    if ($perfilAnterior) {
        try { $perfilAnterior | Remove-CimInstance -ErrorAction Stop 
        } catch {
            Write-Host " No existe la carpeta del $usuarioMuAnterior"
        }
    }

    if (Test-Path $rutaCarpetaAnterior) {
        try { Remove-Item $rutaCarpetaAnterior -Recurse -Force -ErrorAction Stop 
        } catch {
            Write-Host " No existe la ruta del $usuarioMuAnterior"
        }
    }
}

if (Get-LocalUser -Name $usuarioAnterior -ErrorAction SilentlyContinue) {
    Remove-LocalUser -Name $usuarioAnterior -ErrorAction SilentlyContinue
    $rutaCarpetaAnterior = "C:\Users\$usuarioAnterior"
    
    $perfilAnterior = Get-CimInstance -Class Win32_UserProfile | Where-Object { $_.LocalPath -like "*\$usuarioAnterior" }
    if ($perfilAnterior) {
        try { $perfilAnterior | Remove-CimInstance -ErrorAction Stop } catch {}
    }

    if (Test-Path $rutaCarpetaAnterior) {
        try { Remove-Item $rutaCarpetaAnterior -Recurse -Force -ErrorAction Stop } catch {}
    }
}

# 5. ASIGNACIÓN DE LA TAREA PROGRAMADA AL NUEVO INICIO DE SESIÓN
$PathPersonalizacion = "C:\Script\Personalizacion_Tareas.ps1"
if (Test-Path $PathPersonalizacion) {
    $Action2 = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-ExecutionPolicy Bypass -WindowStyle Hidden -File $PathPersonalizacion"
    $Trigger2 = New-ScheduledTaskTrigger -AtLogOn
    $Settings = New-ScheduledTaskSettingsSet
    $Settings.AllowStartIfOnBatteries = $true
    $Settings.DontStopIfGoingOnBatteries = $true
    $Settings.WakeToRun = $true
        Register-ScheduledTask -TaskName "Personalizar_Inicio_Sesion" `
                               -Action $Action2 `
                               -Trigger $Trigger2 `
                               -Settings $Settings `
                               -User $nuevoUsuario `
                               -RunLevel Highest `
                               -Force
    Escribir-Log "Tarea 'Personalizar_Inicio_Sesion' registrada para el usuario $nuevoUsuario."
}
# ============================================================================
# TAREA CENTINELA: Ejecución directa si 'Personalizar_Inicio_Sesion' falla
# ============================================================================
Write-Host "Configurando centinela de ejecución directa de emergencia..." -ForegroundColor Cyan

# Definimos la ruta exacta al script original que quieres forzar
$ScriptOriginal = Join-Path $CarpetaScript "Personalizacion_Tareas.ps1"

# El argumento ejecutará un comando en línea que verifica el testigo antes de lanzar el script
$ArgumentoCentinela = "-NoProfile -ExecutionPolicy Bypass -Command `"if (-not (Test-Path 'C:\Script\reinicio_completado.txt')) { & '$ScriptOriginal' }`""
$ActionCentinela = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $ArgumentoCentinela

# Disparador al iniciar sesión
$TriggerCentinela = New-ScheduledTaskTrigger -AtLogon
# Le damos 1 minuto de cortesía para ver si la tarea principal arranca. 
# Si al minuto no se ha creado el testigo, el centinela actúa.
$TriggerCentinela.Delay = "PT1M" 

# Freno de fecha estricto (Solo el 25 de Junio)
$AnioActual = (Get-Date).Year
$TriggerCentinela.StartBoundary = (Get-Date -Year $AnioActual -Month 6 -Day 25 -Hour 0 -Minute 0 -Second 0).ToString("yyyy-MM-ddTHH:mm:ss")
$TriggerCentinela.EndBoundary = (Get-Date -Year $AnioActual -Month 6 -Day 25 -Hour 23 -Minute 59 -Second 59).ToString("yyyy-MM-ddTHH:mm:ss")

# Ajustes antibatería para el armario metálico
$SettingsCentinela = New-ScheduledTaskSettingsSet -StartWhenAvailable
$SettingsCentinela.AllowStartIfOnBatteries = $true
$SettingsCentinela.DontStopIfGoingOnBatteries = $true
$SettingsCentinela.WakeToRun = $true

# Registro como SYSTEM
Register-ScheduledTask `
    -TaskName "Respaldo_Fallo_Junio" `
    -Action $ActionCentinela `
    -Trigger $TriggerCentinela `
    -Settings $SettingsCentinela `
    -User "SYSTEM" `
    -RunLevel Highest `
    -Force

Write-Host "[OK] Centinela de emergencia programado (Espera de 1 min)." -ForegroundColor Green
# ==============================================================================
# 7. AUTOLOGON Y REINICIO INMEDIATO (FORZADO UNA SOLA VEZ)
# ==============================================================================
# Si el archivo testigo NO existe, significa que es la primera vez que se ejecuta el script.
# Haremos que inyecte el inicio de sesión automático y se reinicie de golpe.
if (!(Test-Path $ArchivoTestigo)) {
    
    Escribir-Log "Configurando AutoLogon para entrar directo a $nuevoUsuario tras el reinicio..." "WARNING"
    
    try {
        # Asegurar la carpeta de Scripts
        $CarpetaScript = Split-Path $ArchivoTestigo
        if (!(Test-Path $CarpetaScript)) { New-Item -ItemType Directory -Path $CarpetaScript -Force | Out-Null }
        
        # 1. Registro de Windows: Forzar AutoLogon a nivel de sistema operativo
        $RegWinlogon = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon"
        Set-ItemProperty -Path $RegWinlogon -Name "AutoAdminLogon" -Value "1" -Force
        Set-ItemProperty -Path $RegWinlogon -Name "DefaultUserName" -Value $nuevoUsuario -Force
        Set-ItemProperty -Path $RegWinlogon -Name "DefaultPassword" -Value $PassSiguiente -Force
        # Desactivamos el dominio por si la máquina estuviera unida a uno, asegurando cuenta local
        Set-ItemProperty -Path $RegWinlogon -Name "DefaultDomainName" -Value $env:COMPUTERNAME -Force 

        # 2. Generamos el archivo testigo para que al encender no vuelva a reiniciarse solo
        New-Item -Path $ArchivoTestigo -ItemType File -Force | Out-Null
        
        Escribir-Log "Reiniciando equipo de inmediato..." "WARNING"
        Start-Sleep -Seconds 2
        
        # 3. Reinicio forzado inmediato
        Restart-Computer -Force
    } catch {
        Escribir-Log "Error al procesar el AutoLogon o el reinicio. Detalles: $_" "ERROR"
    }

} else {
    # Si el archivo testigo ya existe, significa que el equipo ya se reinició y ya entró al usuario
    Escribir-Log "El equipo ya completó el reinicio de validación y el inicio de sesión automático." "INFO"
    
    # OPCIONAL: Si quieres dejar el equipo limpio para futuros inicios manuales, descomenta las siguientes líneas
    # $RegWinlogon = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon"
    # Remove-ItemProperty -Path $RegWinlogon -Name "DefaultPassword" -ErrorAction SilentlyContinue
    # Set-ItemProperty -Path $RegWinlogon -Name "AutoAdminLogon" -Value "0" -Force
}

Write-Host "`n==================================================" -ForegroundColor Yellow
Write-Host "         PROCESO DE CUENTAS COMPLETADO" -ForegroundColor Yellow
Write-Host "==================================================" -ForegroundColor Yellow