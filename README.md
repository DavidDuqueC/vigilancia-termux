# Vigilancia Termux

Sistema de videovigilancia para Android usando **Termux**: detecta movimiento y
ruido con la cámara del teléfono y te envía alertas con clips de video a
**Telegram**. Todo corre dentro del propio teléfono, sin PC y sin abrir puertos
en el router.

> Pensado para un teléfono viejo reutilizado como cámara de seguridad fija.

---

## Cómo funciona

```
Cámara/Mic del teléfono
        │
   [IP Webcam]  ── sirve video+audio en 127.0.0.1:8080
        │
   [vigilante.py en Termux]
        ├─ FFmpeg + NumPy: detecta movimiento y ruido
        ├─ FFmpeg: graba un clip de 8 s al detectar algo
        └─ Telegram: te envía aviso + clip
```

No usa OpenCV (difícil de instalar en Termux). El análisis se hace con
FFmpeg + NumPy, ligero incluso en teléfonos antiguos.

---

## Requisitos

- Un teléfono Android con **Termux** (instálalo desde [F-Droid](https://f-droid.org),
  no desde Play Store, que trae una versión obsoleta).
- La app **IP Webcam** instalada (hace de fuente de cámara y audio).
- Una cuenta de **Telegram** y un bot propio (gratis, se crea en 2 minutos).
- No necesita root para lo básico.

---

## Instalación

### 1. Clona el proyecto en Termux

```bash
pkg install -y git
git clone https://github.com/DavidDuqueC/vigilancia-termux.git
cd vigilancia-termux
```

### 2. Ejecuta el instalador

```bash
bash install.sh
```

Esto instala Python, FFmpeg, NumPy y `requests`, y crea tu archivo de
configuración `config.env`.

### 3. Crea tu bot de Telegram

1. En Telegram, abre **@BotFather** y envía `/newbot`. Sigue las instrucciones.
   Al final te da un **token** (algo como `7123456789:AAH...`).
2. Escríbele un mensaje cualquiera a tu nuevo bot (es obligatorio para que pueda
   responderte).
3. Abre en el navegador, cambiando `TU_TOKEN`:
   ```
   https://api.telegram.org/botTU_TOKEN/getUpdates
   ```
   Busca `"chat":{"id":NUMERO` — ese **NUMERO** es tu chat id.

### 4. Pon tus credenciales

```bash
nano config.env
```

Rellena:
```
TG_TOKEN=tu_token_aqui
TG_CHAT=tu_chat_id_aqui
```
Guarda con `Ctrl+O`, Enter, y sal con `Ctrl+X`.

### 5. Prepara IP Webcam

1. Abre la app **IP Webcam**.
2. Ajusta resolución a `1280x720` (o menos si el teléfono se calienta) y FPS a `15`.
3. Baja al final y pulsa **"Iniciar servidor"**.

### 6. Arranca el vigilante

```bash
python vigilante.py
```

Muévete frente a la cámara o haz ruido: recibirás el aviso y el clip en Telegram.

---

## Ver en vivo (red local)

Con IP Webcam corriendo, desde cualquier dispositivo en la misma WiFi abre en el
navegador la IP del teléfono:

```
http://IP_DEL_TELEFONO:8080
```

(La IP aparece en la pantalla de IP Webcam.)

---

## Limpieza automática de clips

Los clips se guardan en `~/vigilancia`. Para no llenar el teléfono (los clips ya
quedan en tu chat de Telegram), tienes dos opciones:

**Opción A — script en bucle:**
```bash
nohup ./autolimpieza.sh &
```
Borra todos los `.mp4` cada 24 h.

**Opción B — cron:**
```bash
pkg install -y cronie termux-services
sv-enable crond
crontab -e
```
Añade:
```
0 4 * * * rm -f ~/vigilancia/*.mp4
```

---

## Ajustes

Puedes cambiar la sensibilidad y otros parámetros en `config.env`:

| Variable | Qué hace | Por defecto |
|---|---|---|
| `VIG_UMBRAL_MOV` | Sensibilidad de movimiento (mayor = menos sensible) | 12.0 |
| `VIG_UMBRAL_SON` | Sensibilidad de sonido (mayor = menos sensible) | 1500.0 |
| `VIG_COOLDOWN` | Segundos entre clips | 20 |
| `VIG_DURACION` | Duración del clip en segundos | 8 |
| `VIG_HOST` | host:puerto de IP Webcam | 127.0.0.1:8080 |

---

## Consejos para uso 24/7

- En Termux, ejecuta `termux-wake-lock` para que Android no duerma los procesos.
- Quita la optimización de batería para **Termux** e **IP Webcam** en los ajustes
  de Android.
- Usa un **cargador de pared** (no el puerto USB de un PC: no da suficiente
  corriente para alimentar la cámara activa).

---

## Arrancar todo en segundo plano

Para lanzar la vigilancia y dejarla corriendo sin ocupar la terminal, ejecuta
**desde la app Termux en el teléfono** (no por SSH):

```bash
bash arrancar.sh
```

Esto activa `termux-wake-lock`, lanza `vigilante.py` con `nohup` y arranca el
control de batería. Sobrevive a cerrar la terminal y apagar la pantalla, pero
**no** a reiniciar el teléfono (para eso instala la app **Termux:Boot**).

Comprobar y detener:
```bash
cat ~/vigilante.log
pkill -f vigilante.py
```

---

## Control de batería (opcional, requiere root)

Para un teléfono enchufado 24/7, `bateria.sh` corta la carga al 80% y la reanuda
al 75%, para no mantener la batería siempre al 100% (lo que la degrada):

```bash
bash setup_bateria.sh
```

Requiere root (`su`). Ajusta `MAX` y `MIN` dentro de `bateria.sh` si quieres otra
franja. Ver registro: `cat ~/bateria.log`.

> El control usa `/sys/class/power_supply/battery/battery_charging_enabled`.
> No todos los kernels lo exponen; comprueba que exista en tu dispositivo.

---

## Seguridad

- Tu `config.env` con el token **no** se sube a git (está en `.gitignore`).
  No lo compartas.
- Si alguna vez expones el token, regénéralo en @BotFather:
  `/mybots` → tu bot → *API Token* → *Revoke*.

---

## Aviso legal

Úsalo solo para vigilar tu propio espacio. Grabar a terceros sin su
consentimiento puede ser ilegal según tu jurisdicción.

---

## Licencia

MIT. Ver [LICENSE](LICENSE).
