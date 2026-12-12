#!/data/data/com.termux/files/usr/bin/bash
# setup_bateria.sh - Instala y arranca el control de batería de una sola vez.
#
# Ejecutar en Termux (como usuario normal):
#   bash setup_bateria.sh
#
# Hace:
#   1. Verifica que existe bateria.sh en el home.
#   2. Mata cualquier instancia previa.
#   3. Lo arranca en segundo plano con nohup.
#   4. Espera y confirma que quedó vivo, mostrando el log.

HOME_T="/data/data/com.termux/files/home"
SCRIPT="$HOME_T/bateria.sh"
LOG="$HOME_T/bateria.log"

echo "==> Comprobando bateria.sh..."
if [ ! -f "$SCRIPT" ]; then
    echo "ERROR: no existe $SCRIPT. Pásalo primero por scp."
    exit 1
fi

echo "==> Comprobando root..."
if [ "$(su -c 'id -u' 2>/dev/null)" != "0" ]; then
    echo "ERROR: no hay root. Este control necesita su."
    exit 1
fi

echo "==> Deteniendo instancias previas (si las hay)..."
pkill -f "bash $SCRIPT" 2>/dev/null
sleep 1

echo "==> Activando wake-lock para que no lo duerma Android..."
termux-wake-lock 2>/dev/null || echo "   (termux-wake-lock no disponible, continúo)"

echo "==> Arrancando el control de batería en segundo plano..."
nohup bash "$SCRIPT" >/dev/null 2>&1 &
disown 2>/dev/null

sleep 4

echo "==> Verificando..."
if pgrep -f "bash $SCRIPT" >/dev/null; then
    echo "OK: el control de batería está corriendo."
else
    echo "AVISO: no se detecta el proceso. Mira el log abajo."
fi

echo
echo "=== Últimas líneas del log ==="
tail -n 5 "$LOG" 2>/dev/null || echo "(aún sin log)"
echo
echo "Franja de carga: 75% - 80%."
echo "Ver log cuando quieras:   cat ~/bateria.log"
echo "Detener el control:        pkill -f bateria.sh"
