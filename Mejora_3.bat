@echo off
setlocal EnableExtensions DisableDelayedExpansion
title [ SOPORTE CORPORATIVO ] Mantenimiento y Diagnostico HP/Windows
color 0F

REM ============================================================
REM  CONFIGURACION (ajusta aqui)
REM ============================================================
set "SELF=%~f0"
set "HPIA_VER=5.3.7"
set "BRAVE_URL=https://unadvirtualedu-my.sharepoint.com/:u:/g/personal/fabio_benavides_unad_edu_co/IQCOLKHhrz9JTLMK3vRc6vuNAQ28CXZlC9CK5hYHyZkO3xA?e=ISFt0V&download=1"
set "LOGDIR=%ProgramData%\SoporteCorp"
set "LOGFILE=%LOGDIR%\mantenimiento.log"
set "ERRS=0"

REM ============================================================
REM  Verificar privilegios de Administrador (con auto-elevacion)
REM ============================================================
whoami /groups 2>nul | find "S-1-16-12288" >nul
if errorlevel 1 goto NOADMIN
goto ADMINOK

:NOADMIN
if /i "%~1"=="/elev" goto NOADMIN_FINAL
echo.
echo   Solicitando permisos de administrador...
powershell -NoProfile -Command "try { Start-Process -FilePath $env:SELF -ArgumentList '/elev' -Verb RunAs -ErrorAction Stop; exit 0 } catch { exit 1 }" >nul 2>&1
if not errorlevel 1 exit /b 0

:NOADMIN_FINAL
cls
color 0C
echo +================================================================+
echo   [!] ERROR DE PRIVILEGIOS
echo +================================================================+
echo   Este script requiere permisos de ADMINISTRADOR.
echo   Cierra esta ventana, clic derecho sobre el .bat
echo   y selecciona "Ejecutar como administrador".
echo +================================================================+
echo.
pause
exit /b 1

:ADMINOK
if /i "%~1"=="/task" goto RUNTASK
if not exist "%LOGDIR%\" mkdir "%LOGDIR%" >nul 2>&1
call :LOG "===== Inicio de sesion de mantenimiento ====="

REM ============================================================
REM  FASE DE PREPARACION AUTOMATICA
REM ============================================================
cls
color 0F
echo +================================================================+
echo   INICIANDO FASE DE PREPARACION AUTOMATICA
echo +================================================================+
echo.
call :F_LAUNCH NAVEGADORES "Brave y Google Chrome"
echo  [1/3] Verificando estado del sistema...
call :F_SYSCHECK
echo.

echo  [2/3] Instalando/Actualizando Teams, Zoom y apps...
echo       [ INFO ] Esto puede tardar varios minutos.
choice /c SN /t 10 /d S /m "      Ejecutar ahora. S=Si, N=Omitir. Continua solo en 10 s"
if errorlevel 2 goto PREP_SKIP
call :F_PREPAPPS
goto PREP_AGENTS

:PREP_SKIP
echo       [ OMITIDO ] Instalacion/actualizacion omitida por el usuario.

:PREP_AGENTS
echo.
echo  [3/3] Verificando agentes de seguridad y monitoreo...
echo.
call :CHECK_AGENT "Horus" "horus" "horus"
call :CHECK_AGENT "Absolute RPCNET" "rpcnet" "absolute"
call :CHECK_AGENT "ActivTrack" "activtrack" "svctcom"
call :CHECK_AGENT "HP Proactive Insight" "hpvsc" "proactive"
echo.
echo  [ INFO ] Consulta el resultado de los navegadores en la ventana aparte.
echo.
echo +================================================================+
echo   PREPARACION COMPLETADA. PRESIONA UNA TECLA PARA CONTINUAR.
echo +================================================================+
pause >nul

REM ============================================================
REM  MENU PRINCIPAL
REM ============================================================
:MENU
cls
color 0F
echo +================================================================+
echo         MANTENIMIENTO Y DIAGNOSTICO DE EQUIPOS HP/WINDOWS
echo                      SOPORTE CORPORATIVO
echo +================================================================+
echo.
echo   [ ACTUALIZACIONES ]
echo    1.  Actualizar apps instaladas - Winget
echo    2.  Descargar y ejecutar HP Image Assistant - HPIA
echo.
echo   [ POLITICAS GPO ]
echo    3.  Forzar actualizacion de politicas GPO - ventana aislada
echo    4.  Verificar politicas GPO aplicadas - ventana aislada
echo    5.  Limpiar cache GPO y reiniciar - ventana aislada, con confirmacion
echo.
echo   [ UTILIDADES / VERIFICACION ]
echo    6.  Verificar programas instalados vs. lista permitida
echo    7.  Re-verificar Absolute / ActivTrack
echo.
echo   [ MANTENIMIENTO COMPLETO ]
echo    8.  EJECUTAR TODOS LOS PUNTOS AUTOMATICAMENTE
echo.
echo   [ NAVEGADORES ]
echo    9.  Instalar Brave y desinstalar Google Chrome
echo.
echo    0.  SALIR
echo +================================================================+
set "opcion="
set /p "opcion=  Seleccione una opcion: "
if not defined opcion goto MENU
set "opcion=%opcion:"=%"

if "%opcion%"=="1" goto WINGET
if "%opcion%"=="2" goto HPIA
if "%opcion%"=="3" goto GPUPDATE
if "%opcion%"=="4" goto VERIFYGPO
if "%opcion%"=="5" goto CLEANGPO
if "%opcion%"=="6" goto PROGRAMAS
if "%opcion%"=="7" goto CHECKABSOLUTE
if "%opcion%"=="8" goto TODO
if "%opcion%"=="9" goto CAMBIAR_NAVEGADOR
if "%opcion%"=="0" goto FIN

echo.
echo  Opcion invalida.
timeout /t 2 >nul
goto MENU

REM ============================================================
REM  OPCIONES DEL MENU  - cada una usa las subrutinas F_ del final
REM ============================================================
:WINGET
call :HEADER "ACTUALIZANDO APLICACIONES CON WINGET"
echo   Esto puede tardar varios minutos.
echo.
call :F_WINGET_UPGRADE
pause
goto MENU

:HPIA
call :HEADER "HP IMAGE ASSISTANT"
call :F_HPIA
pause
goto MENU

:GPUPDATE
call :HEADER "ACTUALIZANDO POLITICAS DE GRUPO GPO - MODO AISLADO"
echo   Iniciando actualizacion de politicas en ventana separada...
call :F_LAUNCH GPUPDATE "GPUPDATE - Actualizacion de Politicas"
pause
goto MENU

:VERIFYGPO
call :HEADER "VERIFICANDO POLITICAS GPO APLICADAS"
echo   Abriendo ventana aislada para verificar gpresult...
call :F_LAUNCH GPRESULT "VERIFICACION GPO - GPResult"
pause
goto MENU

:CLEANGPO
call :HEADER "LIMPIAR CACHE GPO Y REINICIAR"
echo   ADVERTENCIA: Esto eliminara la cache de politicas locales:
echo     - %SystemRoot%\System32\GroupPolicy
echo     - %SystemRoot%\System32\GroupPolicyUsers
echo     - %ProgramData%\Microsoft\Group Policy\History
echo   Se hace un respaldo previo en: %LOGDIR%
echo   Luego se ejecuta gpupdate y el equipo se reinicia en 60 segundos.
echo   Podras cancelar el reinicio con: shutdown /a
echo.
set "conf="
set /p "conf=  Escribe LIMPIAR para continuar: "
if not defined conf goto CLEANGPO_CANCEL
set "conf=%conf:"=%"
if /i not "%conf%"=="LIMPIAR" goto CLEANGPO_CANCEL
call :F_LAUNCH CLEANGPO "LIMPIEZA CACHE GPO"
echo.
echo   Sigue el avance en la ventana nueva. Para cancelar el reinicio: shutdown /a
pause
goto MENU

:CLEANGPO_CANCEL
echo.
echo   [ CANCELADO ] Operacion cancelada por el usuario.
pause
goto MENU

:CAMBIAR_NAVEGADOR
call :F_LAUNCH NAVEGADORES "Brave y Google Chrome"
pause
goto MENU

:CHECKABSOLUTE
call :HEADER "VERIFICANDO SOFTWARE DE RASTREO"
echo   Analizando procesos y servicios...
echo.
call :CHECK_AGENT "ActivTrack" "activtrack" "svctcom"
call :CHECK_AGENT "Absolute RPCNET" "rpcnet" "absolute"
echo.
pause
goto MENU

REM ============================================================
REM  6 - AUDITORIA DE SOFTWARE (Programas instalados vs. lista permitida)
REM ============================================================
:PROGRAMAS
cls
echo +================================================================+
echo ^|  VERIFICACION DE PROGRAMAS INSTALADOS                          ^|
echo ^|  (contra lista permitida)                                      ^|
echo +================================================================+
echo.

set "RUTA_LISTA=%~dp0programas_permitidos.txt"

if not exist "%RUTA_LISTA%" (
    (
        echo # Lista de programas permitidos
        echo # Un programa por linea. Coincidencia parcial, sin distinguir mayusculas.
        echo # Las entradas de 1 o 2 letras se comparan por nombre exacto.
        echo # Las lineas que empiezan con # son ignoradas.
        echo # Edita este archivo con los programas autorizados de la empresa.
        echo.
        echo Microsoft Office
        echo Microsoft Edge
        echo Google Chrome
        echo Microsoft Teams
        echo Zoom
        echo AnyDesk
        echo 7-Zip
        echo WinRAR
        echo Adobe Acrobat
        echo Adobe Reader Pro
        echo ArcGis Pro
        echo Arduino
        echo Atlas TI
        echo Brave
        echo Cisco packet tracer
        echo Examen de Ingles
        echo Flexsim
        echo Foxit
        echo Google Earth
        echo HeidiSQL
        echo Horus
        echo Hpia
        echo LabView
        echo Lumi
        echo Matlab
        echo MySql
        echo Notepad++
        echo OBS
        echo Office 2024
        echo Office 365
        echo Optikeypro
        echo PDF24
        echo Peazip
        echo php
        echo postgresql
        echo Power Bi
        echo Python
        echo Qgis
        echo R for Windows
        echo RStudio
        echo Sico
        echo Simuladores Fotografia y Tv
        echo SmartPSSLite
        echo spyder
        echo SQL Server Express
        echo SSMS
        echo Taurus
        echo Tobii
        echo Tracker
        echo Visio
        echo Visual Code
        echo Visual Studio
        echo VPN
        echo Zotero
        echo Safe Exam Browser
        echo Nextcloud
        echo Git
        echo Wolf Security
        echo Dataloger DT-173
        echo Audacity
        echo HP Notifications
        echo HP One Agent
        echo HP Update
        echo IHMC CmapTools
        echo Poly Studio
        echo WXP Insights Agent
        echo WXP Insights Analytics
    ) > "%RUTA_LISTA%"
    cls
    echo +================================================================+
    echo ^|  LISTA DE PROGRAMAS PERMITIDOS CREADA                          ^|
    echo +================================================================+
    echo.
    echo  Se creo el archivo de plantilla:
    echo    %RUTA_LISTA%
    echo.
    echo  Editalo con un programa permitido por linea, guarda los cambios
    echo  y vuelve a ejecutar esta opcion para hacer la comparacion.
    echo.
    pause
    goto MENU
)

call :VERIFICAR_PERMITIDOS
echo.
pause
goto MENU

REM ============================================================
REM  8 - MANTENIMIENTO COMPLETO
REM ============================================================
:TODO
color 0A
set "ERRS=0"
call :HEADER "EJECUTANDO MANTENIMIENTO COMPLETO AUTOMATICO"
echo   Notas:
echo    - Winget y GPUPDATE se abren en ventanas aisladas.
echo    - HP Image Assistant lanza su instalador al final.
echo    - El resultado queda registrado en: %LOGFILE%
echo.
call :LOG "--- Mantenimiento completo: inicio ---"

echo  [ 1/3] Iniciando Winget en ventana aislada...
call :F_LAUNCH WINGET "WINGET - Actualizando Aplicaciones"

echo  [ 2/3] Iniciando GPUPDATE en ventana aislada...
call :F_LAUNCH GPUPDATE "GPUPDATE - Actualizacion de Politicas"

echo  [ 3/3] HP Image Assistant...
call :F_HPIA || set /a ERRS+=1

call :LOG "--- Mantenimiento completo: fin, pasos con error: %ERRS% ---"
echo.
echo +================================================================+
echo   RESUMEN
echo +================================================================+
echo   Ventanas aisladas abiertas: WINGET y GPUPDATE.
echo   Puedes cerrarlas cuando terminen.
echo.
if "%ERRS%"=="0" (
    echo   [ OK ] MANTENIMIENTO COMPLETADO SIN ERRORES.
) else (
    echo   [ AVISO ] MANTENIMIENTO COMPLETADO CON %ERRS% PASO/S CON ERROR. Revisa los mensajes anteriores.
)
echo   Registro: %LOGFILE%
echo +================================================================+
pause
color 0F
goto MENU

REM ============================================================
:FIN
cls
color 0F
echo.
echo +================================================================+
echo   CERRANDO HERRAMIENTA DE MANTENIMIENTO... HASTA PRONTO.
echo +================================================================+
call :LOG "===== Fin de sesion ====="
ping -n 3 127.0.0.1 >nul
endlocal
exit /b 0


REM ############################################################
REM  TAREAS EN VENTANA AISLADA
REM  Se lanzan con:  cmd /c call "este.bat" /task NOMBRE
REM ############################################################
:RUNTASK
set "TASK=%~2"
if /i "%TASK%"=="NAVEGADORES" goto T_NAVEGADORES
if /i "%TASK%"=="NAVEGADORES_RUN" goto F_CAMBIAR_NAVEGADOR
if /i "%TASK%"=="GPUPDATE" call :T_GPUPDATE
if /i "%TASK%"=="GPRESULT" call :T_GPRESULT
if /i "%TASK%"=="WINGET"   call :T_WINGET
if /i "%TASK%"=="CLEANGPO" call :T_CLEANGPO
exit /b 0

:T_NAVEGADORES
title Brave y Google Chrome
call :HEADER "INSTALAR BRAVE Y DESINSTALAR GOOGLE CHROME"
powershell -NoProfile -Command "$m = [Threading.Mutex]::new($false,'Local\SoporteCorpNavegadores'); try { try { $ok=$m.WaitOne(0) } catch [Threading.AbandonedMutexException] { $ok=$true }; if (!$ok) { Write-Host 'Ya hay una tarea de navegadores en curso.'; exit 2 }; try { & $env:SELF /task NAVEGADORES_RUN; exit $LASTEXITCODE } finally { $m.ReleaseMutex() } } finally { $m.Dispose() }"
set "NAV_RC=%errorlevel%"
echo.
echo   Fin de la tarea de navegadores. Codigo %NAV_RC%.
pause
exit /b %NAV_RC%

:T_GPUPDATE
title GPUPDATE - Actualizacion de Politicas
call :HEADER "ACTUALIZANDO POLITICAS DE GRUPO GPO"
echo   Directivas esperadas, se verifican con la opcion 4:
echo    - GPO_CP_Cert_Autoenrollment Compute
echo    - GPO_CP_Cert_Autoenrollment User
echo    - GPO_CP_802.1x_Adapter_Prueba
echo.
echo   Ejecutando gpupdate /force ...
echo N | gpupdate /force
echo.
echo   [ INFO ] Si gpupdate indico que se requiere cerrar sesion o reiniciar, hazlo al terminar.
call :LOG "gpupdate /force ejecutado"
echo.
echo   PROCESO FINALIZADO
pause
exit /b 0

:T_GPRESULT
title VERIFICACION GPO - GPResult
call :HEADER "VERIFICACION DE POLITICAS DE GRUPO"
set "GPR=%TEMP%\gpresult_check.txt"
echo   Generando reporte, puede tardar unos segundos...
gpresult /r /scope computer > "%GPR%" 2>&1
gpresult /r /scope user >> "%GPR%" 2>&1
type "%GPR%"
echo.
echo +================================================================+
echo   DIRECTIVAS ESPERADAS
echo +================================================================+
call :CHECK_GPO "GPO_CP_Cert_Autoenrollment"
call :CHECK_GPO "GPO_CP_802.1x_Adapter_Prueba"
echo.
echo   [ INFO ] Reporte completo guardado en: %GPR%
echo.
echo   FIN DEL REPORTE
pause
exit /b 0

:T_WINGET
title WINGET - Actualizando Aplicaciones
call :HEADER "ACTUALIZACION DE APLICACIONES - WINGET"
echo   Este proceso puede tardar varios minutos.
echo.
call :F_WINGET_UPGRADE
echo.
echo   PROCESO FINALIZADO
pause
exit /b 0

:T_CLEANGPO
title LIMPIEZA CACHE GPO
call :HEADER "LIMPIANDO CACHE DE POLITICAS LOCALES"
call :GETSTAMP
set "BK=%LOGDIR%\GPO_backup_%STAMP%"
set "BKFAIL="
echo   Respaldando en: %BK%
mkdir "%BK%" >nul 2>&1
if exist "%SystemRoot%\System32\GroupPolicy\" (xcopy "%SystemRoot%\System32\GroupPolicy" "%BK%\GroupPolicy\" /e /i /h /y /q >nul 2>&1 & if errorlevel 2 set "BKFAIL=1")
if exist "%SystemRoot%\System32\GroupPolicyUsers\" (xcopy "%SystemRoot%\System32\GroupPolicyUsers" "%BK%\GroupPolicyUsers\" /e /i /h /y /q >nul 2>&1 & if errorlevel 2 set "BKFAIL=1")
if exist "%ProgramData%\Microsoft\Group Policy\History\" (xcopy "%ProgramData%\Microsoft\Group Policy\History" "%BK%\History\" /e /i /h /y /q >nul 2>&1 & if errorlevel 2 set "BKFAIL=1")
if defined BKFAIL (
    echo   [ ERROR ] Fallo el respaldo. No se elimina nada.
    call :LOG "Limpieza GPO abortada: fallo respaldo"
    pause
    exit /b 1
)
echo   [ OK ] Respaldo creado.
echo.
echo   Eliminando cache de politicas...
rd /s /q "%SystemRoot%\System32\GroupPolicy" >nul 2>&1
rd /s /q "%SystemRoot%\System32\GroupPolicyUsers" >nul 2>&1
rd /s /q "%ProgramData%\Microsoft\Group Policy\History" >nul 2>&1
echo   [ OK ] Cache eliminada.
call :LOG "Cache GPO eliminada, respaldo en %BK%"
echo.
echo   Actualizando politicas...
echo N | gpupdate /force
echo.
shutdown /r /t 60 /c "Limpieza GPO - Soporte Corporativo"
if errorlevel 1 (
    echo   [ ERROR ] No se pudo programar el reinicio. Reinicia el equipo manualmente.
) else (
    echo   [ OK ] Reinicio programado en 60 segundos. Cancela con: shutdown /a
)
echo.
pause
exit /b 0


REM ############################################################
REM  SUBRUTINAS - FUNCIONES
REM  Convencion: devuelven 0 si salio bien y 1 si hubo error
REM ############################################################

:HEADER
cls
echo +================================================================+
echo   %~1
echo +================================================================+
echo.
exit /b 0

:LOG
if not exist "%LOGDIR%\" mkdir "%LOGDIR%" >nul 2>&1
>>"%LOGFILE%" echo [%date% %time%] %~1
exit /b 0

:GETSTAMP
set "STAMP="
for /f "delims=" %%I in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmmss"') do set "STAMP=%%I"
if not defined STAMP set "STAMP=manual"
exit /b 0

:F_LAUNCH
REM  %1 = nombre de la tarea, %2 = titulo de la ventana
start %2 cmd /c call "%SELF%" /task %1
echo   [ OK ] Ventana aislada iniciada.
call :LOG "Ventana aislada: %~1"
exit /b 0

:CHECK_AGENT
REM  %1 = nombre, %2 y %3 = patrones a buscar en procesos y servicios
set "AG_PROC="
set "AG_SVC="
tasklist 2>nul | findstr /i /l /c:"%~2" /c:"%~3" >nul && set "AG_PROC=1"
sc query state= all 2>nul | findstr /i /l /c:"%~2" /c:"%~3" >nul && set "AG_SVC=1"
if defined AG_PROC (
    echo       [ ACTIVO ] %~1 detectado en ejecucion.
    call :LOG "Agente %~1: ACTIVO"
    exit /b 0
)
if defined AG_SVC (
    echo       [ SERVICIO ] %~1: servicio instalado pero sin proceso en ejecucion.
    call :LOG "Agente %~1: servicio sin proceso"
    exit /b 1
)
echo       [ INACTIVO ] %~1 no encontrado.
call :LOG "Agente %~1: NO ENCONTRADO"
exit /b 1

:CHECK_GPO
findstr /i /l /c:"%~1" "%GPR%" >nul 2>&1
if errorlevel 1 (
    echo       [ NO ENCONTRADA ] %~1
) else (
    echo       [ APLICADA ] %~1
)
exit /b 0

:WG_RESULT
set "WGRC=%errorlevel%"
if "%WGRC%"=="0" (
    echo       [ OK ] %~1
) else (
    echo       [ AVISO ] %~1 devolvio codigo %WGRC%. Si ya estaba instalado o actualizado es normal.
)
call :LOG "winget %~1 codigo %WGRC%"
exit /b 0

REM ------------------------------------------------------------
:F_SYSCHECK
ver
powershell -NoProfile -Command "try { $d = Get-PSDrive -Name C -ErrorAction Stop; Write-Host ('      Espacio libre en C: ' + [math]::Round($d.Free/1GB,1) + ' GB') } catch { Write-Host '      No se pudo leer el espacio en disco.' }"
where winget >nul 2>&1
if errorlevel 1 (
    echo       [ AVISO ] winget no esta disponible en esta sesion.
) else (
    echo       [ OK ] winget disponible.
)
echo       [ OK ] Verificacion terminada.
exit /b 0

:F_PREPAPPS
where winget >nul 2>&1
if errorlevel 1 (
    echo       [ ERROR ] winget no esta disponible en este equipo o sesion.
    call :LOG "winget no disponible"
    exit /b 1
)
echo       Instalando Microsoft Teams...
winget install --id Microsoft.Teams --exact --source winget --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
call :WG_RESULT "Teams"
echo       Instalando Zoom...
winget install --id Zoom.Zoom --exact --source winget --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
call :WG_RESULT "Zoom"
echo       Actualizando aplicaciones instaladas...
call :F_WINGET_UPGRADE
exit /b 0


REM ------------------------------------------------------------
:F_CAMBIAR_NAVEGADOR
echo       Verificando Brave...
call :F_BRAVE_INSTALADO
if not errorlevel 1 goto F_QUITAR_CHROME

echo       Intentando instalar Brave desde SharePoint...
powershell -NoProfile -NonInteractive -Command "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; $dir = Join-Path $env:TEMP ('Brave-' + [guid]::NewGuid()); $exe = Join-Path $dir 'BraveSetup.exe'; try { [void](New-Item -ItemType Directory -Path $dir); Invoke-WebRequest -UseBasicParsing -Uri $env:BRAVE_URL -OutFile $exe -TimeoutSec 90; $sig = Get-AuthenticodeSignature -LiteralPath $exe; if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '(?:^|,\s*)(?:CN|O)=Brave Software(?:,|\b)') { throw 'La descarga no es un EXE con firma valida de Brave Software.' }; $setup = Start-Process -FilePath $exe -ArgumentList '/silent','/install' -Wait -PassThru; if ($setup.ExitCode -ne 0) { throw ('Codigo del instalador: ' + $setup.ExitCode) }; exit 0 } catch { Write-Host ('      [ AVISO ] SharePoint/instalador: ' + $_.Exception.Message); exit 1 } finally { Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue }"
if errorlevel 1 goto F_BRAVE_WINGET
call :F_BRAVE_INSTALADO
if not errorlevel 1 goto F_QUITAR_CHROME

:F_BRAVE_WINGET
echo       Instalando Brave con WinGet...
winget install --id Brave.Brave --exact --source winget --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
call :F_BRAVE_INSTALADO
if not errorlevel 1 goto F_QUITAR_CHROME
echo       [ ERROR ] Brave no se pudo verificar. Chrome se conserva.
call :LOG "Brave: instalacion no verificada; Chrome conservado"
exit /b 1

:F_BRAVE_INSTALADO
for %%D in ("%ProgramFiles%" "%ProgramFiles(x86)%" "%ProgramW6432%" "%LocalAppData%") do (
    if not "%%~D"=="" if exist "%%~D\BraveSoftware\Brave-Browser\Application\brave.exe" exit /b 0
)
exit /b 1

:F_QUITAR_CHROME
echo       [ OK ] Brave esta instalado.
call :LOG "Brave: instalado y verificado"
echo       Desinstalando Google Chrome...
powershell -NoProfile -Command "try { $code = (Get-Content -LiteralPath $env:SELF -Raw -ErrorAction Stop) -split '(?m)^:CHROME_PS_BEGIN\r?$',2; . ([scriptblock]::Create($code[1])) } catch { Write-Host ('[ ERROR ] ' + $_.Exception.Message); exit 1 }"
set "CHROME_RC=%errorlevel%"
if "%CHROME_RC%"=="0" (
    echo       [ OK ] Google Chrome ya no esta instalado.
    call :LOG "Google Chrome: ausencia verificada"
    exit /b 0
)
echo       [ AVISO ] No se confirmo la desinstalacion. Revisa los mensajes anteriores.
call :LOG "Google Chrome: desinstalacion sin confirmar, codigo %CHROME_RC%"
exit /b 1

:F_WINGET_UPGRADE
where winget >nul 2>&1
if errorlevel 1 (
    echo       [ ERROR ] winget no esta disponible en este equipo o sesion.
    call :LOG "winget no disponible"
    exit /b 1
)
winget upgrade --all --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
call :WG_RESULT "Actualizacion de aplicaciones"
exit /b 0

:F_HPIA
set "HPIA_URL=https://hpia.hpcloud.hp.com/downloads/hpia/hp-hpia-%HPIA_VER%.exe"
set "HPIA_DIR=%TEMP%\HPIA"
set "HPIA_EXE=%HPIA_DIR%\hp-hpia-%HPIA_VER%.exe"
if not exist "%HPIA_DIR%\" mkdir "%HPIA_DIR%" >nul 2>&1
if exist "%HPIA_EXE%" del /q /f "%HPIA_EXE%" >nul 2>&1
echo       Descargando HP Image Assistant v%HPIA_VER% ...
powershell -NoProfile -Command "try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; $ProgressPreference = 'SilentlyContinue'; Invoke-WebRequest -UseBasicParsing -Uri $env:HPIA_URL -OutFile $env:HPIA_EXE -ErrorAction Stop; exit 0 } catch { Write-Host ('      ' + $_.Exception.Message); exit 1 }"
if errorlevel 1 goto F_HPIA_FAIL
set "HPIA_SIZE=0"
for %%F in ("%HPIA_EXE%") do set "HPIA_SIZE=%%~zF"
if %HPIA_SIZE% LSS 1000000 goto F_HPIA_FAIL
echo       [ OK ] Descarga completada.
start "" "%HPIA_EXE%"
echo       [ OK ] Instalador lanzado. Sigue el asistente en pantalla.
call :LOG "HPIA %HPIA_VER% lanzado"
exit /b 0

:F_HPIA_FAIL
echo       [ ERROR ] No fue posible descargar HP Image Assistant v%HPIA_VER%.
echo                 Revisa conexion/proxy, o cambia HPIA_VER al inicio del script.
echo                 Abriendo la pagina oficial de descarga de HP...
start "" "https://ftp.ext.hp.com/pub/caps-softpaq/cmit/HPIA.html"
call :LOG "HPIA %HPIA_VER%: fallo la descarga"
exit /b 1

REM ------------------------------------------------------------
REM  Subrutina: compara programas instalados con la lista permitida
REM ------------------------------------------------------------
:VERIFICAR_PERMITIDOS
echo   Comparando programas instalados contra la lista permitida...
echo.

set "PS1=%TEMP%\verificar_programas.ps1"
> "%PS1%" echo $ErrorActionPreference = 'SilentlyContinue'
>> "%PS1%" echo $ruta = '%~dp0programas_permitidos.txt'
>> "%PS1%" echo $permitidos = @(Get-Content -LiteralPath $ruta ^| Where-Object { $_ -match '\S' -and $_ -notmatch '\A\s*#' } ^| ForEach-Object { $_.Trim().ToLower() })
>> "%PS1%" echo $keys = @(
>> "%PS1%" echo     'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
>> "%PS1%" echo     'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
>> "%PS1%" echo     'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
>> "%PS1%" echo )
>> "%PS1%" echo $apps = @(Get-ItemProperty -Path $keys ^| Where-Object { $_.DisplayName -and $_.DisplayName -notmatch '\A(KB\d+^|Update for ^|Security Update^|Hotfix)' -and $_.SystemComponent -ne 1 -and $_.ParentKeyName -eq $null } ^| Select-Object -ExpandProperty DisplayName -Unique ^| Sort-Object)
>> "%PS1%" echo $noPermitidos = New-Object System.Collections.ArrayList
>> "%PS1%" echo $siPermitidos = 0
>> "%PS1%" echo foreach ($app in $apps) {
>> "%PS1%" echo     $name = $app.ToLower()
>> "%PS1%" echo     $match = $false
>> "%PS1%" echo     foreach ($p in $permitidos) {
>> "%PS1%" echo         if ($p.Length -lt 3) { if ($name -eq $p) { $match = $true; break } }
>> "%PS1%" echo         elseif ($name.Contains($p)) { $match = $true; break }
>> "%PS1%" echo     }
>> "%PS1%" echo     if ($match) { $siPermitidos++ } else { [void]$noPermitidos.Add($app) }
>> "%PS1%" echo }
>> "%PS1%" echo Write-Host ''
>> "%PS1%" echo Write-Host '=== PROGRAMAS NO INCLUIDOS EN LA LISTA PERMITIDA ===' -ForegroundColor Yellow
>> "%PS1%" echo if ($noPermitidos.Count -eq 0) {
>> "%PS1%" echo     Write-Host '  [ OK ] Todos los programas instalados estan en la lista permitida.' -ForegroundColor Green
>> "%PS1%" echo } else {
>> "%PS1%" echo     $noPermitidos ^| ForEach-Object { Write-Host ('  [X] ' + $_) -ForegroundColor Red }
>> "%PS1%" echo }
>> "%PS1%" echo Write-Host ''
>> "%PS1%" echo Write-Host '=== RESUMEN ===' -ForegroundColor Cyan
>> "%PS1%" echo Write-Host ('  Programas detectados : ' + $apps.Count)
>> "%PS1%" echo Write-Host ('  Permitidos           : ' + $siPermitidos) -ForegroundColor Green
>> "%PS1%" echo Write-Host ('  No permitidos        : ' + $noPermitidos.Count) -ForegroundColor Red

powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%"
del /q /f "%PS1%" >nul 2>&1
exit /b 0

:CHROME_PS_BEGIN
$ErrorActionPreference = 'Stop'
$keys = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
    'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'
)
$roots = @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramW6432, $env:LOCALAPPDATA) |
    Where-Object { $_ } | Sort-Object -Unique
$dirs = foreach ($root in $roots) { Join-Path $root 'Google\Chrome\Application' }
function Get-ChromeEntries {
    foreach ($key in $keys) {
        if (Test-Path -LiteralPath $key) {
            Get-ItemProperty -Path "$key\*" | Where-Object { $_.DisplayName -eq 'Google Chrome' }
        }
    }
}
function Test-ChromePresent {
    foreach ($dir in $dirs) { if (Test-Path -LiteralPath "$dir\chrome.exe") { return $true } }
    return (@(Get-ChromeEntries).Count -gt 0)
}
function Start-ChromeRemoval($file, $options) {
    try {
        $p = Start-Process -FilePath $file -ArgumentList $options -PassThru -Wait
        Write-Host "      $file - codigo $($p.ExitCode)"
        if ($p.ExitCode -eq 3010) { Write-Host '      Se requiere reiniciar Windows.' }
    } catch { Write-Host $_.Exception.Message }
}
if (!(Test-ChromePresent)) { Write-Host '      Chrome no se detecto.'; exit 0 }
if (Get-Process -Name chrome -ErrorAction SilentlyContinue) {
    Write-Host '      Guarda tu trabajo y cierra Chrome. Esperando hasta 60 segundos...'
    for ($i=0; $i -lt 30; $i++) {
        if (!(Get-Process -Name chrome -ErrorAction SilentlyContinue)) { break }
        Start-Sleep 2
    }
    if (Get-Process -Name chrome -ErrorAction SilentlyContinue) {
        Write-Host '      Chrome sigue abierto. Cierralo y usa la opcion 9.'
        exit 3
    }
}
foreach ($app in @(Get-ChromeEntries)) {
    if ($app.WindowsInstaller -eq 1 -and $app.PSChildName -match '^\{[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\}$') {
        Start-ChromeRemoval "$env:SystemRoot\System32\msiexec.exe" "/x $($app.PSChildName) /qn /norestart"
    }
}
$entries = @(Get-ChromeEntries)
foreach ($dir in $dirs) {
    if (!(Test-Path -LiteralPath "$dir\chrome.exe")) { continue }
    $versions = Get-ChildItem -LiteralPath $dir -Directory |
        Where-Object { $_.Name -match '^\d+\.\d+\.\d+\.\d+$' } |
        Sort-Object { [version]$_.Name } -Descending
    foreach ($ver in $versions) {
        $setup = Join-Path $ver.FullName 'Installer\setup.exe'
        if (!(Test-Path -LiteralPath $setup)) { continue }
        $sig = Get-AuthenticodeSignature -LiteralPath $setup
        if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '(?:^|,\s*)O=Google (LLC|Inc\.)(?:,|$)') { continue }
        $opts = '--uninstall --force-uninstall --channel=stable'
        if ($dir -ne "$env:LOCALAPPDATA\Google\Chrome\Application") { $opts += ' --system-level' }
        $entry = $entries | Where-Object { $_.UninstallString -and $_.UninstallString.Contains($setup) } | Select-Object -First 1
        if ($entry.UninstallString -match '--multi-install') { $opts += ' --multi-install --chrome' }
        Start-ChromeRemoval $setup $opts
        break
    }
}
if ((Test-ChromePresent) -and (Get-Command winget.exe -ErrorAction SilentlyContinue)) {
    Write-Host '      Reintentando con WinGet...'
    winget.exe uninstall --id Google.Chrome --exact --silent --accept-source-agreements --disable-interactivity
    Write-Host "      WinGet - codigo $LASTEXITCODE"
}
for ($i=0; $i -lt 5; $i++) {
    if (!(Test-ChromePresent)) { exit 0 }
    Start-Sleep 1
}
Write-Host '      Aun hay archivos de programa o registros de instalacion de Chrome.'
exit 1
