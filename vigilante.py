#!/data/data/com.termux/files/usr/bin/python
# -*- coding: utf-8 -*-
"""
Vigilante: detección de movimiento y ruido con alertas a Telegram.

Funciona en Termux (Android) usando IP Webcam como fuente de cámara/audio
y FFmpeg + NumPy para el análisis. Sin OpenCV.

- Detecta movimiento comparando cuadros del stream MJPEG.
- Detecta ruido fuerte midiendo el nivel RMS del audio.
- Al disparar, graba un clip de video+audio y lo envía a Telegram.

Configuración: copia 'config.example' a 'config.env' y rellena tus datos,
o exporta las variables de entorno antes de ejecutar. NUNCA pongas tus
credenciales directamente en este archivo si vas a compartirlo.

Uso:
    python vigilante.py
"""

import os
import time
import threading
import subprocess
from datetime import datetime

import numpy as np

try:
    import requests
except ImportError:
    requests = None


# ---------- Carga de configuración ----------
def _cargar_config_env():
    """Lee un archivo config.env (KEY=VALOR) si existe, junto al script."""
    ruta = os.path.join(os.path.dirname(os.path.abspath(__file__)), "config.env")
    if not os.path.isfile(ruta):
        return
    with open(ruta, "r", encoding="utf-8") as f:
        for linea in f:
            linea = linea.strip()
            if not linea or linea.startswith("#") or "=" not in linea:
                continue
            clave, _, valor = linea.partition("=")
            os.environ.setdefault(clave.strip(), valor.strip().strip('"').strip("'"))


_cargar_config_env()


# ---------- Parámetros (ajustables por entorno) ----------
HOST = os.environ.get("VIG_HOST", "127.0.0.1:8080")
URL_VIDEO = f"http://{HOST}/video"
URL_AUDIO = f"http://{HOST}/audio.wav"

CARPETA = os.path.expanduser(os.environ.get("VIG_CARPETA", "~/vigilancia"))

TOKEN = os.environ.get("TG_TOKEN", "")
CHAT_ID = os.environ.get("TG_CHAT", "")
TELEGRAM_ACTIVO = bool(TOKEN) and bool(CHAT_ID)

UMBRAL_MOVIMIENTO = float(os.environ.get("VIG_UMBRAL_MOV", "12.0"))
UMBRAL_SONIDO = float(os.environ.get("VIG_UMBRAL_SON", "1500.0"))
COOLDOWN = int(os.environ.get("VIG_COOLDOWN", "20"))
DURACION_CLIP = int(os.environ.get("VIG_DURACION", "8"))

ANCHO_ANALISIS = int(os.environ.get("VIG_ANCHO", "160"))
ALTO_ANALISIS = int(os.environ.get("VIG_ALTO", "120"))
# -----------------------------------------------------------

ultimo_evento = 0.0
lock = threading.Lock()


def log(msg):
    print(f"[{datetime.now().strftime('%H:%M:%S')}] {msg}", flush=True)


def tg_mensaje(texto):
    if not (TELEGRAM_ACTIVO and requests):
        return
    try:
        requests.post(
            f"https://api.telegram.org/bot{TOKEN}/sendMessage",
            data={"chat_id": CHAT_ID, "text": texto},
            timeout=15,
        )
    except Exception as e:
        log(f"Telegram texto falló: {e}")


def tg_video(ruta, caption):
    if not (TELEGRAM_ACTIVO and requests):
        return
    try:
        with open(ruta, "rb") as f:
            requests.post(
                f"https://api.telegram.org/bot{TOKEN}/sendVideo",
                data={"chat_id": CHAT_ID, "caption": caption},
                files={"video": f},
                timeout=120,
            )
    except Exception as e:
        log(f"Telegram video falló: {e}")


def grabar_clip(motivo):
    global ultimo_evento
    with lock:
        if time.time() - ultimo_evento < COOLDOWN:
            return
        ultimo_evento = time.time()

    ts = datetime.now().strftime("%Y%m%d_%H%M%S")
    salida = os.path.join(CARPETA, f"evento_{ts}.mp4")
    log(f"EVENTO: {motivo} -> grabando {DURACION_CLIP}s en {salida}")

    tg_mensaje(
        f"🚨 {motivo}\n🕒 {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}\n"
        f"Grabando clip de {DURACION_CLIP}s..."
    )

    cmd = [
        "ffmpeg", "-y", "-loglevel", "error",
        "-i", URL_VIDEO,
        "-i", URL_AUDIO,
        "-t", str(DURACION_CLIP),
        "-c:v", "libx264", "-preset", "ultrafast", "-crf", "28",
        "-c:a", "aac", "-b:a", "64k",
        "-pix_fmt", "yuv420p",
        salida,
    ]
    try:
        subprocess.run(cmd, timeout=DURACION_CLIP + 25)
        if os.path.exists(salida) and os.path.getsize(salida) > 0:
            log(f"Clip guardado: {salida} ({os.path.getsize(salida)//1024} KB)")
            tg_video(salida, f"Evidencia: {motivo}")
        else:
            log("Aviso: el clip no se generó (revisa el stream).")
            tg_mensaje("⚠️ El clip no se generó (revisa el stream).")
    except subprocess.TimeoutExpired:
        log("Aviso: la grabación tardó demasiado y se canceló.")
    except Exception as e:
        log(f"Error grabando clip: {e}")


def vigilar_video():
    cmd = [
        "ffmpeg", "-loglevel", "quiet",
        "-i", URL_VIDEO,
        "-vf", f"scale={ANCHO_ANALISIS}:{ALTO_ANALISIS}",
        "-pix_fmt", "gray",
        "-f", "rawvideo", "-r", "4",
        "pipe:1",
    ]
    tam = ANCHO_ANALISIS * ALTO_ANALISIS
    while True:
        log("Conectando al video...")
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE)
        anterior = None
        while True:
            datos = proc.stdout.read(tam)
            if len(datos) < tam:
                log("Video cortado, reintentando en 3s...")
                proc.kill()
                time.sleep(3)
                break
            cuadro = np.frombuffer(datos, dtype=np.uint8).astype(np.int16)
            if anterior is not None:
                diff = np.abs(cuadro - anterior).mean()
                if diff > UMBRAL_MOVIMIENTO:
                    log(f"movimiento diff={diff:.1f}")
                    threading.Thread(
                        target=grabar_clip,
                        args=(f"Movimiento (diff={diff:.1f})",),
                        daemon=True,
                    ).start()
            anterior = cuadro


def vigilar_audio():
    cmd = [
        "ffmpeg", "-loglevel", "quiet",
        "-i", URL_AUDIO,
        "-f", "s16le", "-ac", "1", "-ar", "16000",
        "pipe:1",
    ]
    bloque = 16000 * 2
    while True:
        log("Conectando al audio...")
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE)
        while True:
            datos = proc.stdout.read(bloque)
            if not datos:
                log("Audio cortado, reintentando en 3s...")
                proc.kill()
                time.sleep(3)
                break
            muestras = np.frombuffer(datos, dtype=np.int16).astype(np.float32)
            if muestras.size == 0:
                continue
            rms = float(np.sqrt(np.mean(muestras ** 2)))
            if rms > UMBRAL_SONIDO:
                log(f"sonido rms={rms:.0f}")
                threading.Thread(
                    target=grabar_clip,
                    args=(f"Sonido fuerte (rms={rms:.0f})",),
                    daemon=True,
                ).start()


def main():
    os.makedirs(CARPETA, exist_ok=True)
    log(f"Vigilante iniciado. Clips en: {CARPETA}")
    log(f"Umbral movimiento={UMBRAL_MOVIMIENTO}, sonido={UMBRAL_SONIDO}")
    if TELEGRAM_ACTIVO and requests:
        log("Telegram: ACTIVADO")
        tg_mensaje("🟢 Vigilante iniciado y vigilando.")
    elif TELEGRAM_ACTIVO and not requests:
        log("Telegram configurado pero falta 'requests' (pip install requests).")
    else:
        log("Telegram: desactivado (configura TG_TOKEN y TG_CHAT).")
    log("Observa los valores 'diff=' y 'rms=' para calibrar. Ctrl+C para salir.")

    threading.Thread(target=vigilar_audio, daemon=True).start()
    try:
        vigilar_video()
    except KeyboardInterrupt:
        log("Detenido por el usuario.")


if __name__ == "__main__":
    main()
