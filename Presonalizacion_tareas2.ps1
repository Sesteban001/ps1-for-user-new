# ============================================================
# MISION: Configuración del Entorno de Usuario (Fondo e Iconos)
# ============================================================

# Captura dinámica de la ruta local donde se ejecuta el script
$CarpetaScript = $PSScriptRoot
if ([string]::IsNullOrEmpty($CarpetaScript)) { $CarpetaScript = "C:\Script" }

# Limpieza de perfil de usuario
try {
    $rutaPerfil = $env:USERPROFILE
    if (Test-Path $rutaPerfil) {
        $carpetasALimpiar = @("Documents","Downloads","Desktop","Music","Videos","Pictures","AppData\Local\Temp")
        foreach ($sub in $carpetasALimpiar) {
            $full = Join-Path $rutaPerfil $sub
            if (Test-Path $full) {
                Get-ChildItem -Path $full -Recurse -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
        if (Get-Command "Escribir-Log" -ErrorAction SilentlyContinue) {
            Escribir-Log "Limpieza de subcarpetas completada."
        } else {
            Write-Host "Limpieza de subcarpetas completada en $rutaPerfil." -ForegroundColor Gray
        }
    }
} catch { 
    Write-Host "Error limpiando perfil: $($_.Exception.Message)" -ForegroundColor Red 
}

# 1. Fondo de Pantalla Local
$rutaFondo = Join-Path $CarpetaScript "fondo.png"

if (Test-Path $rutaFondo) {
    Set-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name "Wallpaper" -Value $rutaFondo
    
    $code = @"
    using System;
    using System.Runtime.InteropServices;

    public class Win32 {
        [DllImport("user32.dll", CharSet = CharSet.Auto)]
        public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
    }
"@

    # Se añade -ErrorAction SilentlyContinue por si se ejecuta dos veces en la misma sesión
    Add-Type -TypeDefinition $code -ErrorAction SilentlyContinue
    [Win32]::SystemParametersInfo(0x14, 0, $rutaFondo, 0x01 -bor 0x02)
    
    Write-Host "Fondo de pantalla actualizado correctamente." -ForegroundColor Green
} else {
    Write-Warning "No se encontró el archivo de imagen en: $rutaFondo"
}

# Rutas de aplicación instalada e instaladores locales
$PathChrome = "${env:ProgramFiles}\Google\Chrome\Application\chrome.exe"
$PathSEB = "${env:ProgramFiles}\SafeExamBrowser\Application\SafeExamBrowser.exe"
$chromeExe = Join-Path $CarpetaScript "Chrome_Setup.exe"
$sebExe = Join-Path $CarpetaScript "SEB_Setup.exe"

# Instalación Local de Chrome
if (Test-Path $PathChrome) {
    Write-Host "Google Chrome ya está instalado. Omitiendo." -ForegroundColor Green
    if (Test-Path $chromeExe) { Remove-Item $chromeExe -Force }
} else {
    if (Test-Path $chromeExe) {
        Write-Host "Chrome no detectado. Instalando la Aplicación Chrome de forma local..." -ForegroundColor Yellow
        Start-Process -FilePath $chromeExe -ArgumentList "/silent /install" -Wait
        Remove-Item $chromeExe -Force
    } else {
        Write-Warning "No se encontró el instalador $chromeExe"
    }
}

# Instalación Local de SEB
if (Test-Path $PathSEB) {
    Write-Host "SafeExamBrowser ya está instalado. Omitiendo." -ForegroundColor Green
    if (Test-Path $sebExe) { Remove-Item $sebExe -Force }
} else {
    if (Test-Path $sebExe) {
        Write-Host "SafeExamBrowser no detectado. Instalando SafeExamBrowser..." -ForegroundColor Yellow
        Start-Process -FilePath $sebExe -ArgumentList "/silent /install" -Wait
        Remove-Item $sebExe -Force
    } else {
        Write-Warning "No se encontró el instalador $sebExe"
    }
}

# === RECREACIÓN LIMPIA DE ACCESOS DIRECTOS ===
$desk = [Environment]::GetFolderPath("Desktop")
$AccesosVerificar = @("Campus VDI R4.lnk", "Campus Digital.lnk", "SafeExamBrowser.lnk", "Campus VDI.lnk", "R4.lnk")

Write-Host "`n=== COMPROBANDO Y LIMPIANDO ACCESOS DIRECTOS EN EL ESCRITORIO ===" -ForegroundColor Yellow
Write-Host "Buscando en: $desk`n" -ForegroundColor Gray

foreach ($Nombre in $AccesosVerificar) {
    $RutaCompleta = Join-Path $desk $Nombre
    
    if (Test-Path $RutaCompleta) {
        # SOLUCIONADO: Ahora usa $RutaCompleta para eliminar el antiguo de forma efectiva
        Remove-Item $RutaCompleta -Force -ErrorAction SilentlyContinue
        Write-Host "[ELIMINADO] Acceso antiguo detectado y quitado: $Nombre" -ForegroundColor Yellow
    } else {
        Write-Host "NO EXISTE: $Nombre (Limpio para crear)" -ForegroundColor Gray
    }
}
Write-Host "--------------------------------------------------" -ForegroundColor Gray

# Creación de nuevos accesos directos de Chrome
if (Test-Path $PathChrome) {
    $ws = New-Object -ComObject WScript.Shell
    $links = @{ "R4" = "https://r4.campusvdi.es"; "Campus Digital" = "https://campusvdi.es" }
    foreach ($n in $links.Keys) {
        $s = $ws.CreateShortcut((Join-Path $desk "$n.lnk"))
        $s.TargetPath = $PathChrome
        $s.Arguments = $links[$n]
        $s.Save()
        Write-Host "[CREADO] Acceso directo generado: $n" -ForegroundColor Green
    }
}

# Creación de nuevo acceso directo de SEB
if (Test-Path $PathSEB) {
    $ws = New-Object -ComObject WScript.Shell
    $s = $ws.CreateShortcut((Join-Path $desk "SafeExamBrowser.lnk"))
    $s.TargetPath = $PathSEB
    $s.Arguments = "http://www.fpvirtualaragon.es"
    $s.Save()
    Write-Host "[CREADO] Acceso directo generado: SafeExamBrowser" -ForegroundColor Green
}

# ============================================================================
# 5. AUTO-LIMPIEZA DE SEGURIDAD (ELIMINAR TAREA Y DESPUÉS ARCHIVO TESTIGO)
# ============================================================================
Write-Host "`nDesactivando AutoLogon de seguridad..." -ForegroundColor Cyan
$regWin = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon"
Set-ItemProperty -Path $regWin -Name "AutoAdminLogon" -Value "0"
Remove-ItemProperty -Path $regWin -Name "DefaultPassword" -ErrorAction SilentlyContinue

Write-Host "Paso 1: Eliminando la tarea programada actual de Junio..." -ForegroundColor Cyan
$NombreTarea = "Personalizar_Inicio_Sesion" 
Unregister-ScheduledTask -TaskName $NombreTarea -Confirm:$false -ErrorAction SilentlyContinue

# ============================================================================
# TAREA DE RESPALDO AL Personalizar_Inicio_Sesion (AL REINICIO)
# ============================================================================
$NombreTarea = "Personalizar_Inicio_Sesion"

# Comprobamos si la tarea existe en el registro de Windows
if (Get-ScheduledTask -TaskName $NombreTarea -ErrorAction SilentlyContinue) {
    # Si existe, la eliminamos sin pedir confirmación
    Unregister-ScheduledTask -TaskName $NombreTarea -Confirm:$false
    Write-Host "[MANTENIMIENTO] La tarea '$NombreTarea' ha sido eliminada correctamente." -ForegroundColor Green
} else {
    Write-Host "[INFO] La tarea '$NombreTarea' no existía o ya había sido eliminada." -ForegroundColor Gray
}