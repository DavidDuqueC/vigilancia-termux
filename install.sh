#!/data/data/com.termux/files/usr/bin/bash
# install.sh - Prepara el entorno en Termux para el vigilante.
#
# Ejecutar dentro de Termux, en la carpeta del proyecto:
#   bash install.sh

set -e

echo "==> Actualizando repositorios de Termux..."
pkg update -y

echo "==> Instalando dependencias (python, ffmpeg, numpy)..."
pkg install -y python ffmpeg python-numpy

echo "==> Instalando 'requests' (para Telegram)..."
pip install requests

echo "==> Dando permisos de ejecución a los scripts..."
chmod +x autolimpieza.sh 2>/dev/null || true

echo "==> Preparando archivo de configuración..."
if [ ! -f config.env ]; then
    cp config.example config.env
    echo "    Se creó 'config.env'. Edítalo y pon tu TG_TOKEN y TG_CHAT:"
    echo "        nano config.env"
else
    echo "    Ya existe 'config.env' (no se sobrescribe)."
fi

echo
echo "==================================================================="
echo " Instalación lista."
echo
echo " FALTA, y es imprescindible:"
echo "  1. Instalar la app IP Webcam en el teléfono y pulsar 'Iniciar servidor'."
echo "  2. Editar config.env con tus credenciales de Telegram:"
echo "        nano config.env"
echo
echo " Luego arranca el vigilante con:"
echo "        python vigilante.py"
echo "==================================================================="
