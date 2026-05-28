# ============================================================
# MISION: Configuración del Entorno de Usuario (Fondo e Iconos)
# ============================================================

# Limpieza de perfil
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

# 1. Fondo de Pantalla
$rutaFondo = "C:\Script\fondo.png"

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

    # CORRECCIÓN 1: Silenciamos si el tipo ya existe en la memoria para evitar atascos
    Add-Type -TypeDefinition $code -ErrorAction SilentlyContinue
    
    [Win32]::SystemParametersInfo(0x14, 0, $rutaFondo, 0x01 -bor 0x02)
    Write-Host "Fondo de pantalla actualizado correctamente." -ForegroundColor Green
} else {
    Write-Warning "No se encontró el archivo de imagen en: $rutaFondo"
}

$CarpetaScript = "C:\Script"
$PathChrome = "${env:ProgramFiles}\Google\Chrome\Application\chrome.exe"
$PathSEB = "${env:ProgramFiles}\SafeExamBrowser\Application\SafeExamBrowser.exe"
$chromeExe = Join-Path $CarpetaScript "Chrome_Setup.exe"
$sebExe = Join-Path $CarpetaScript "SEB_Setup.exe"

# Instalación Chrome
if ((Test-Path $PathChrome)) {
    Write-Host " Google Chrome ya está instalado. Omitiendo." -ForegroundColor Green
    if (Test-Path $chromeExe) { Remove-Item $chromeExe -Force }
} else {
    if (Test-Path $chromeExe) {
        Write-Host " Chrome no detectado. Instalando la Aplicacion Chrome..." -ForegroundColor Yellow
        Start-Process -FilePath $chromeExe -ArgumentList "/silent /install" -Wait
        Remove-Item $chromeExe -Force
    }
}

# Instalación SEB
if ((Test-Path $PathSEB)) {
    Write-Host "SafeExamBrowser ya está instalado. Omitiendo." -ForegroundColor Green
    if (Test-Path $sebExe) { Remove-Item $sebExe -Force }
} else {
    if (Test-Path $sebExe) {
        Write-Host " SafeExamBrowser no detectado. Instalando..." -ForegroundColor Yellow
        
        # CORRECCIÓN 2: Parámetros reales 100% silenciosos para instaladores de SEB
        Start-Process -FilePath $sebExe -ArgumentList "/verysilent /norestart /supressmsgboxes" -Wait
        Remove-Item $sebExe -Force
    }
}

# Comprobación de los accesos directos viejos
$desk = [Environment]::GetFolderPath("Desktop")
$AccesosVerificar = @("Campus VDI R4.lnk", "Campus Digital.lnk", "SafeExamBrowser.lnk", "Campus VDI.lnk", "R4.lnk")

Write-Host "=== COMPROBANDO ACCESOS DIRECTOS EN EL ESCRITORIO ===" -ForegroundColor Yellow
$ws = New-Object -ComObject WScript.Shell

foreach ($Nombre in $AccesosVerificar) {
    $RutaCompleta = Join-Path $desk $Nombre
    if (Test-Path $RutaCompleta) {
        # CORRECCIÓN 3: Se cambia $RutaAcceso (que no existía) por $RutaCompleta para que limpie de verdad
        Remove-Item $RutaCompleta -Force -ErrorAction SilentlyContinue
        Write-Host "ELIMINADO ACCESO VIEJO: $Nombre" -ForegroundColor Green
    }
}

# 2. Recreación de Accesos Directos de Chrome
if (Test-Path $PathChrome) {
    $ws = New-Object -ComObject WScript.Shell
    $links = @{ "R4" = "https://r4.campusvdi.es"; "Campus Digital" = "https://campusvdi.es" }
    foreach ($n in $links.Keys) {
        $s = $ws.CreateShortcut((Join-Path $desk "$n.lnk"))
        $s.TargetPath = $PathChrome
        $s.Arguments = $links[$n]
        $s.Save()
    }
}

# 3. Acceso Directo Safe Exam Browser
if (Test-Path $PathSEB) {
    $ws = New-Object -ComObject WScript.Shell
    $s = $ws.CreateShortcut((Join-Path $desk "SafeExamBrowser.lnk"))
    $s.TargetPath = $PathSEB
    $s.Arguments = "http://www.fpvirtualaragon.es"
    $s.Save()
}

# ============================================================================
# 5. AUTO-LIMPIEZA DE SEGURIDAD (ELIMINAR TAREA Y DESPUÉS ARCHIVO TESTIGO)
# ============================================================================
Write-Host "Desactivando AutoLogon de seguridad..." -ForegroundColor Cyan
$regWin = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon"
Set-ItemProperty -Path $regWin -Name "AutoAdminLogon" -Value "0"
Remove-ItemProperty -Path $regWin -Name "DefaultPassword" -ErrorAction SilentlyContinue

$NombreTarea = "Personalizar_Inicio_Sesion"

if (Get-ScheduledTask -TaskName $NombreTarea -ErrorAction SilentlyContinue) {
    Unregister-ScheduledTask -TaskName $NombreTarea -Confirm:$false -ErrorAction SilentlyContinue
    Unregister-ScheduledTask -TaskName "Respaldo_Fallo_Junio" -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host "[MANTENIMIENTO] Las tareas de examen han sido eliminadas." -ForegroundColor Green
}

# ============================================================================
# TAREA DE LIMPIEZA AUTOMÁTICA EN OCTUBRE (AL REINICIO)
# ============================================================================
$ArgumentoLimpieza = "-NoProfile -Command `"if (Test-Path 'C:\Script\reinicio_completado.txt') { Remove-Item 'C:\Script\reinicio_completado.txt' -Force }`""
$Action4 = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $ArgumentoLimpieza
$Trigger4 = New-ScheduledTaskTrigger -AtStartup

$AnioActual = (Get-Date).Year
$Trigger4.StartBoundary = (Get-Date -Year $AnioActual -Month 10 -Day 1 -Hour 0 -Minute 0 -Second 0).ToString("yyyy-MM-ddTHH:mm:ss")

Register-ScheduledTask -TaskName "Limpieza_Testigo_Octubre" -Action $Action4 -Trigger $Trigger4 -User "SYSTEM" -RunLevel Highest -Force

Write-Host "Tarea de limpieza programada para el primer reinicio de Octubre." -ForegroundColor Cyan

Clear-History
Write-Host "`n[PROCESO COMPLETADO] Equipo de examen listo de forma segura." -ForegroundColor Green

shutdown /s/f /t 120