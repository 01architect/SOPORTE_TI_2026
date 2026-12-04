# ============================================================
#  desplegar.ps1 — publica el sitio en el servidor
#  Taller de despliegue · Soporte de TI
#
#  Uso:  clic derecho sobre el archivo → "Ejecutar con PowerShell"
#        o desde PowerShell:   .\desplegar.ps1
# ============================================================

# --- 1. Configuración: lo único que hay que cambiar ---------
$usuario  = "jloayza"             # su usuario de Linux
$servidor = "192.168.1.47"        # la IP de su máquina virtual
$origen   = "$PSScriptRoot\sitio\*"            # la carpeta local del sitio
$destino  = "/var/www/comercialandina/"        # la carpeta en el servidor

# --- 2. Aviso de lo que se va a hacer ------------------------
Write-Host ""
Write-Host "  Publicando sitio" -ForegroundColor Cyan
Write-Host "  origen  : $origen"
Write-Host "  destino : $usuario@$servidor`:$destino"
Write-Host ""

# --- 3. La subida --------------------------------------------
scp -r $origen "$usuario@$servidor`:$destino"

# --- 4. Resultado --------------------------------------------
#  $LASTEXITCODE guarda el codigo de salida del ultimo programa.
#  0 significa que termino bien; cualquier otro numero, que fallo.
if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "  Sitio publicado correctamente." -ForegroundColor Green
    Write-Host "  Abra: http://comercialandina.local" -ForegroundColor Green
    Write-Host ""
} else {
    Write-Host ""
    Write-Host "  Fallo la publicacion (codigo $LASTEXITCODE)." -ForegroundColor Red
    Write-Host "  Revise que la maquina virtual este encendida y la IP sea correcta." -ForegroundColor Red
    Write-Host ""
}
