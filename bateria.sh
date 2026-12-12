#!/data/data/com.termux/files/usr/bin/bash
# bateria.sh - Mantiene la batería en una franja sana (requiere root).
#
# Diseño: el bucle corre como usuario NORMAL de Termux (sobrevive en segundo
# plano con nohup). Solo invoca 'su' en ráfagas cortas para leer el nivel y
# cortar/reanudar la carga. Esto evita que LineageOS mate el proceso al cerrar
# la sesión de root.
#
# Para un teléfono enchufado 24/7: corta la carga al llegar a MAX y la reanuda
# al bajar a MIN, para no vivir siempre al 100%.
#
# Uso (como usuario normal, NO con su):
#   nohup bash bateria.sh >/dev/null 2>&1 &
#
# Detener:  pkill -f bateria.sh

MAX=80          # corta la carga al llegar a este %
MIN=75          # reanuda la carga al bajar a este %
INTERVALO=120   # segundos entre revisiones

CAP="/sys/class/power_supply/battery/capacity"
CTRL="/sys/class/power_supply/battery/battery_charging_enabled"
LOG="$HOME/bateria.log"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG"; }

# Comprobación de root una sola vez.
if [ "$(su -c 'id -u' 2>/dev/null)" != "0" ]; then
    echo "No hay root disponible (su falló). No se puede controlar la carga."
    exit 1
fi

log "Control de batería iniciado (MIN=$MIN MAX=$MAX)"

while true; do
    nivel=$(su -c "cat $CAP" 2>/dev/null)

    # Si la lectura no es un número, espera y reintenta.
    if ! [ "$nivel" -ge 0 ] 2>/dev/null; then
        sleep "$INTERVALO"
        continue
    fi

    estado=$(su -c "cat $CTRL" 2>/dev/null)

    if [ "$nivel" -ge "$MAX" ] && [ "$estado" != "0" ]; then
        su -c "echo 0 > $CTRL"
        log "Nivel $nivel% >= $MAX% -> carga CORTADA"
    elif [ "$nivel" -le "$MIN" ] && [ "$estado" != "1" ]; then
        su -c "echo 1 > $CTRL"
        log "Nivel $nivel% <= $MIN% -> carga REANUDADA"
    fi

    sleep "$INTERVALO"
done
