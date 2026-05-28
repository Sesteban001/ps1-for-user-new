# ============================================================
# 1. FORZAR EJECUCIÓN COMO ADMINISTRADOR
# ============================================================
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    Start-Process powershell.exe -ArgumentList $Arguments -Verb RunAs
    exit
}

# ==============================
# CONFIGURACIÓN Y FUNCIONES
# ==============================
$AdminNew = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name.Split("\")[1]

# FUNCIÓN NECESARIA: Comprueba si un programa está en el registro de Windows
function Test-IsInstalled ($Nombre) {
    $instalados = Get-ItemProperty HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\* , 
                  HKLM:\Software\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall\* -ErrorAction SilentlyContinue
    return $instalados | Where-Object { $_.DisplayName -like "*$Nombre*" }
}

# ==============================
# FUNCIÓN DE LIMPIEZA
# ==============================
$Escritorios = @(
    "$env:USERPROFILE\Desktop\*",
    "$env:USERPROFILE\Downloads\*",
    "$env:USERPROFILE\Pictures\*",
    "$env:USERPROFILE\Videos\*"
)

Write-Host "Iniciando limpieza de carpetas personales..." -ForegroundColor Cyan

foreach ($Ruta in $Escritorios) {
    if (Test-Path $Ruta) {
        Get-ChildItem -Path $Ruta -Include * -Recurse -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "[OK] Limpieza en: $Ruta" -ForegroundColor Green
    }
}

Clear-RecycleBin -Confirm:$false -ErrorAction SilentlyContinue

# ==============================
# CREAR ACCESOS DIRECTOS (CHROME)
# ==============================
$PublicDesktop = [System.Environment]::GetFolderPath("CommonDesktopDirectory")
$WshShell = New-Object -ComObject WScript.Shell
$ChromePath = "${env:ProgramFiles}\Google\Chrome\Application\chrome.exe"
if (-not (Test-Path $ChromePath)) { $ChromePath = "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe" }

$Sitios = @{ "Campus VDI" = "https://campusvdi.es"; "R4 Campus" = "https://r4.campusvdi.es/login" }

foreach ($Nombre in $Sitios.Keys) {
    $RutaEnlace = Join-Path $PublicDesktop "$Nombre.lnk"
    $Shortcut = $WshShell.CreateShortcut($RutaEnlace)
    if (Test-Path $ChromePath) {
        $Shortcut.TargetPath = $ChromePath
        $Shortcut.Arguments = $Sitios[$Nombre]
        $Shortcut.IconLocation = "$ChromePath, 0"
    } else {
        $Shortcut.TargetPath = $Sitios[$Nombre]
    }
    $Shortcut.Save()
}

# ==============================
# CONEXIÓN WIFI (Distancia)
# ==============================
$ssid = "Distancia"
$pass = "K@yP8dAd"
$escPass = $pass.Replace("&", "&amp;").Replace("<", "&lt;").Replace(">", "&gt;").Replace("'", "&apos;").Replace('"', "&quot;")

$xml = @"
<?xml version="1.0"?>
<WLANProfile xmlns="http://www.microsoft.com/networking/WLAN/profile/v1">
    <name>$ssid</name>
    <SSIDConfig><SSID><name>$ssid</name></SSID></SSIDConfig>
    <connectionType>ESS</connectionType>
    <connectionMode>auto</connectionMode>
    <MSM>
        <security>
            <authEncryption>
                <authentication>WPA2PSK</authentication>
                <encryption>AES</encryption>
                <useOneX>false</useOneX>
            </authEncryption>
            <sharedKey>
                <keyType>passPhrase</keyType>
                <protected>false</protected>
                <keyMaterial>$escPass</keyMaterial>
            </sharedKey>
        </security>
    </MSM>
</WLANProfile>
"@

$path = "$env:TEMP\wifi.xml"
$xml | Out-File $path -Encoding UTF8
netsh wlan add profile filename="$path" user=all
netsh wlan connect name="$ssid"
Remove-Item $path -Force


# ==============================
# INSTALACIÓN DE APPS (MODO AUTOMÁTICO)
# ==============================
$CarpetaInstaladores = $PSScriptRoot
$Archivos = Get-ChildItem -Path $CarpetaInstaladores -Include *.exe, *.msi -Recurse

foreach ($Instalador in $Archivos) {
    $Nombre = $Instalador.BaseName
    $Ruta = $Instalador.FullName

    # 1. Comprobar si ya está instalado para no repetir el proceso
    if (Test-IsInstalled $Nombre) {
        Write-Host "[OK] $Nombre ya está instalado" -ForegroundColor Gray
        continue
    }

    Write-Host "[INSTALANDO] $Nombre de forma automática..." -ForegroundColor Yellow

    try {
        if ($Instalador.Extension -eq ".msi") {
            # /qn: Quiet, no UI (Silencioso, sin interfaz)
            # /norestart: Evita que el equipo se reinicie a mitad del script
            $proc = Start-Process msiexec.exe -ArgumentList "/i `"$Ruta`" /qn /norestart /passive" -Wait -PassThru
        }
        else {
            # Comandos universales para .exe (S, silent, quiet, verysilent, supessmsgboxes)
            # /SUPPRESSMSGBOXES: Responde automáticamente "Sí/Aceptar" a ventanas de error o confirmación
            $ArgumentosSilenciosos = "/S /silent /quiet /VERYSILENT /norestart /SUPPRESSMSGBOXES /CLOSEAPPLICATIONS"
            $proc = Start-Process $Ruta -ArgumentList $ArgumentosSilenciosos -Wait -PassThru
        }

        if ($proc.ExitCode -eq 0 -or $proc.ExitCode -eq 3010) {
            Write-Host "[OK] Instalado correctamente: $Nombre" -ForegroundColor Green
        }
    } catch {
        Write-Warning "No se pudo automatizar la instalación de $Nombre"
    }
}

# ==============================
# TAREA PROGRAMADA OCS
# ==============================
$ocsPath = "C:\Program Files\OCS Inventory Agent\OCSInventory.exe"
if (Test-Path $ocsPath) {
    $taskName = "OCS Inventory AutoStart"
    $action = New-ScheduledTaskAction -Execute $ocsPath
    $trigger = New-ScheduledTaskTrigger -AtLogOn
    $principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount
    Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Force
    Write-Host "Tarea OCS creada." -ForegroundColor Green
}

# ==============================
# SALIDA DE DOMINIO Y REINICIO
# ==============================
# Nota: Solo se ejecutará si el equipo está realmente en un dominio.
# Se ha quitado el -Restart de aquí para que el script termine de limpiar.
try {
    # Remove-Computer -UnjoinDomainCredential "DOMINIO\UsuarioAdmin" -Force -ErrorAction SilentlyContinue
} catch {}

Clear-History
Write-Host "Proceso completado. Reiniciando equipo..." -ForegroundColor Red
Start-Sleep -Seconds 5
Restart-Computer -Force