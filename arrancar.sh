#!/data/data/com.termux/files/usr/bin/bash
# arrancar.sh - Lanza todo el sistema de vigilancia en segundo plano.
#
# EJECUTAR DESDE LA APP TERMUX EN EL TELÉFONO (no por SSH), para que los
# procesos queden colgando del teléfono y no de la sesión SSH.
#
#   bash arrancar.sh
#
# Deja corriendo:
#   - vigilante.py   (detección de movimiento/ruido + Telegram)
#   - bateria.sh     (control de carga 75-80%, vía setup_bateria.sh)
#
# Sobrevive a cerrar SSH, cerrar la ventana de Termux y apagar la pantalla
# (con wake-lock). NO sobrevive a reiniciar el teléfono: para eso hace falta
# la app Termux:Boot.

HOME_T="/data/data/com.termux/files/home"
cd "$HOME_T" || exit 1

echo "==> Activando wake-lock (evita que Android duerma los procesos)..."
termux-wake-lock 2>/dev/null || echo "   (termux-wake-lock no disponible)"

echo "==> Deteniendo instancias previas de vigilante..."
pkill -f "python $HOME_T/vigilante.py" 2>/dev/null
pkill -f "python vigilante.py" 2>/dev/null
sleep 1

echo "==> Arrancando vigilante.py en segundo plano..."
nohup python "$HOME_T/vigilante.py" > "$HOME_T/vigilante.log" 2>&1 &
disown 2>/dev/null
sleep 3

echo "==> Arrancando control de batería..."
if [ -f "$HOME_T/setup_bateria.sh" ]; then
    bash "$HOME_T/setup_bateria.sh"
else
    echo "   (no se encontró setup_bateria.sh; se omite el control de batería)"
fi

echo
echo "==> Verificando procesos..."
if pgrep -f "python.*vigilante.py" >/dev/null; then
    echo "   vigilante.py: CORRIENDO"
else
    echo "   vigilante.py: NO corre (revisa ~/vigilante.log)"
fi
if pgrep -f "bash $HOME_T/bateria.sh" >/dev/null; then
    echo "   bateria.sh:   CORRIENDO"
else
    echo "   bateria.sh:   NO corre (revisa ~/bateria.log)"
fi

echo
echo "=== Últimas líneas de vigilante.log ==="
tail -n 6 "$HOME_T/vigilante.log" 2>/dev/null || echo "(aún sin log)"

echo
echo "Comprobar logs cuando quieras:"
echo "   cat ~/vigilante.log"
echo "   cat ~/bateria.log"
echo "Detener todo:"
echo "   pkill -f vigilante.py ; pkill -f $HOME_T/bateria.sh"
