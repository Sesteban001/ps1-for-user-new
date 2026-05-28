$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    # Si no es administrador, relanza el PROPIO script pidiendo permisos
    $Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    Start-Process powershell.exe -ArgumentList $Arguments -Verb RunAs
    exit
}
powershell -ExecutionPolicy Bypass -Command "Start-Process powershell -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File \"C:\Users\Administrador\Downloads\Descargar_todo_en_uno_US_AdminNuevo.ps1\"' -Verb RunAs"
# ==============================================================================
# NUEVO SISTEMA DE DESCARGA DIRECTA (ADAPTADO A GOOGLE DRIVE 2026)
# ==============================================================================
# 1. Configura el diccionario con tus IDs reales de Google Drive o URLs directas
$DiccionarioArchivos = @{
    "Programador_de_Tareas.ps1"                = "1ilfB6e2gAlec0ZrPP__Y32pOfStPwpt7"
    "Gestion_Usuarios.ps1"                     = "1KLue8MJrAAbIR9vXViss_0V47F7P5SaP"
    "Personalizacion_Tareas.ps1"               = "1134tGIG723Ul1UWFpl9qFY-yvvE3tYtw"
    "ChromeSetup.exe"                          = "1VLX8QBa7mm8aYGVbdQ89uDvUNf3CG0YU"
    "fondo.png"                                = "1QKFRx6zTAOR7KbDzfkjt5mLpoq4cGcOE" # Ejemplo hibrido
}
 
# 2. Configura la carpeta contenedora
$CarpetaTrabajo = "C:\Script"

# Asegurar que la carpeta contenedora existe en el disco
if (!(Test-Path $CarpetaTrabajo)) { 
    New-Item -ItemType Directory -Path $CarpetaTrabajo -Force | Out-Null 
}

# ==============================================================================
# 2.B COMPROBACI�N DE PROGRAMAS YA INSTALADOS en Archivos de Programa
# ==============================================================================
Write-Host "Verificando si los ejecutables ya est�n instalados..." -ForegroundColor Yellow

# Mapeamos el instalador con las rutas t�picas donde se instalan sus ejecutables reales
$ChequeoInstalaciones = @{
    "ChromeSetup.exe"                                  = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe")
}

# Filtramos el diccionario de forma segura recolectando lo instalado
$ArchivosAQuitar = @()
foreach ($Archivo in $DiccionarioArchivos.Keys) {
    if ($ChequeoInstalaciones.ContainsKey($Archivo)) {
        $YaInstalado = $false
        foreach ($RutaInstalacion in $ChequeoInstalaciones[$Archivo]) {
            if (Test-Path $RutaInstalacion) {
                $YaInstalado = $true
                break
            }
        }
        
        if ($YaInstalado) {
            Write-Host "[OMITIDO] El programa para '$Archivo' ya est� instalado en el sistema. Se salta la descarga." -ForegroundColor DarkGreen
            $ArchivosAQuitar += $Archivo
        }
    }
}

# Removemos del diccionario original limpiamente fuera del bucle
foreach ($Innecesario in $ArchivosAQuitar) {
    $DiccionarioArchivos.Remove($Innecesario)
}

Write-Host "--------------------------------------------------" -ForegroundColor Yellow

# Si despu�s del filtro no queda nada por descargar, avisamos
if ($DiccionarioArchivos.Count -eq 0) {
    Write-Host "Todos los archivos requeridos ya est�n en el sistema o los programas est�n instalados." -ForegroundColor Green
} else {

    Write-Host "==================================================" -ForegroundColor Yellow
    Write-Host "  INICIANDO DESCARGAS CON SISTEMA DRIVE-BYPASS" -ForegroundColor Yellow
    Write-Host "==================================================" -ForegroundColor Yellow

    # 3. Recorrer cada archivo del diccionario de forma autom�tica (Solo los que sobrevivieron al filtro)
    # CORRECCI�N: Se cambi� la variable del bucle a $NombreArchivo para que coincida con el c�digo interno
    foreach ($NombreArchivo in $DiccionarioArchivos.Keys) {
        $Valor = $DiccionarioArchivos[$NombreArchivo]
        
        # Construimos la ruta completa combinando la carpeta con el nombre del archivo
        $DestinoCompleto = Join-Path $CarpetaTrabajo $NombreArchivo

        Write-Host "`n[CONEXI�N] Procesando: $NombreArchivo..." -ForegroundColor Cyan

        try {
            # Creamos una sesi�n web para mantener la comunicaci�n con Google
            $Sesion = New-Object Microsoft.PowerShell.Commands.WebRequestSession

            # SOPORTE H�BRIDO: Si el valor es una URL completa (http), la usa directo. Si no, usa el bypass de Drive.
            if ($Valor -like "http*") {
                $UrlDescargaFinal = $Valor
            } else {
                $UrlDescargaFinal = "https://drive.usercontent.google.com/download?id=$Valor&export=download&confirm=t"
            }
     
            # Ejecutar la descarga apuntando al archivo final espec�fico
            Invoke-WebRequest -Uri $UrlDescargaFinal -OutFile $DestinoCompleto -WebSession $Sesion -UserAgent "Mozilla/5.0 (Windows NT 10.0; Win64; x64)" -ErrorAction Stop

            # Verificar el contenido para cazar redirecciones HTML err�neas
            $PrimerasLineas = Get-Content $DestinoCompleto -Head 1 -ErrorAction SilentlyContinue
            if ($PrimerasLineas -match "<!DOCTYPE html>") {
                Write-Host "[ERROR] Se descarg� c�digo HTML para '$NombreArchivo'. Comprueba que el archivo est� compartido p�blicamente en Drive o que el ID sea correcto." -ForegroundColor Red
            } else {
                $Tamano = (Get-Item $DestinoCompleto).Length / 1KB
               Write-Host ("[ÉXITO] ¡Descargado correctamente! Tamaño: {0:N2} KB" -f $Tamano) -ForegroundColor Green
            }

        } catch {
            Write-Host "[ERROR CR�TICO] Error al descargar $NombreArchivo. Detalles: $_" -ForegroundColor Red
            # Verificaci�n de residuos en caso de fallo
            Get-ChildItem -Path $CarpetaTrabajo -Filter $NombreArchivo -Recurse -ErrorAction SilentlyContinue
        }
    }
}

Write-Host "`n==================================================" -ForegroundColor Yellow
Write-Host "              PROCESO FINALIZADO" -ForegroundColor Yellow
Write-Host "==================================================" -ForegroundColor Yellow

$RutaScript = "C:\Script\Programador_de_Tareas.ps1"
& $RutaScript

$el = Join-Path $PSScriptRoot "2_In.ps1"
Remove-Item -Path $el -ErrorAction SilentlyContinue
