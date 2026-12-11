#!/data/data/com.termux/files/usr/bin/bash
# autolimpieza.sh
# Corre en bucle y cada 24 horas borra TODOS los .mp4 de la carpeta de clips.
# Pensado para liberar espacio cuando los clips ya quedaron en tu chat de Telegram.
#
# Uso:
#   ./autolimpieza.sh              -> en primer plano (Ctrl+C para parar)
#   nohup ./autolimpieza.sh &      -> en segundo plano
#
# Registro en ~/autolimpieza.log

CARPETA="${VIG_CARPETA:-$HOME/vigilancia}"
CARPETA="${CARPETA/#\~/$HOME}"
INTERVALO=$((24 * 60 * 60))   # 24 horas
LOG="$HOME/autolimpieza.log"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Autolimpieza iniciada en $CARPETA" >> "$LOG"

while true; do
    sleep "$INTERVALO"
    if [ -d "$CARPETA" ]; then
        n=$(find "$CARPETA" -maxdepth 1 -name '*.mp4' | wc -l)
        rm -f "$CARPETA"/*.mp4
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] Borrados $n clips" >> "$LOG"
    else
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] Carpeta $CARPETA no existe" >> "$LOG"
    fi
done
