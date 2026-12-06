#!/system/bin/sh
# hdmi-autosource: abre la entrada HDMI al conectar el cable.
# Senal: log de AwAudioManagerPolicy "HDMI Hotplug (BOOT): portId=N, connected=true|false"
# (el hotplug HDMI no se expone en /sys; extcon solo informa CVBS).

MODDIR=${0%/*}
CONF=/data/adb/hdmi-autosource.conf
LOG=/data/local/tmp/hdmi-autosource.log

# Valores por defecto (se pueden sobrescribir en $CONF)
INPUT=HDMI2          # entrada que se abre: HDMI1 / HDMI2 / HDMI3
PORT=2               # portId del log que corresponde a esa entrada
DEBOUNCE=5           # segundos: ignora eventos repetidos dentro de esta ventana
HOME_ON_UNPLUG=1     # 1 = al desconectar, volver al inicio si AwLiveTv esta delante
OPEN_ON_BOOT=1       # 1 = al arrancar, abrir la entrada si el cable ya estaba conectado
HOME_ON_BOOT=1       # 1 = al arrancar sin cable, si magcubicos esta delante, lanzar HOME
VERBOSE=0            # 1 = registrar en $LOG

[ -f "$CONF" ] && . "$CONF"

log() { [ "$VERBOSE" = 1 ] && echo "$(date '+%F %T') $*" >> "$LOG"; }

until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 5; done
sleep 10

top_is_livetv() {
  dumpsys activity activities 2>/dev/null | grep -m1 topResumedActivity | grep -q com.softwinner.awlivetv
}

open_hdmi() {
  if top_is_livetv; then
    log "connect: AwLiveTv ya delante, no relanzo"
    return
  fi
  log "connect: abro $INPUT"
  am start -n com.softwinner.awlivetv/.MainActivity -f 0x10008000 --es input_source "$INPUT" >/dev/null 2>&1
}

go_home() {
  [ "$HOME_ON_UNPLUG" = 1 ] || return
  if top_is_livetv; then
    log "disconnect: vuelvo al inicio"
    am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null 2>&1
  fi
}

last_state=""
last_ts=0

# Arranque con el cable ya puesto: el hotplug ocurrio antes de que escuchemos.
# Miramos el ultimo evento de ese puerto que quede en el buffer de logcat.
if [ "${OPEN_ON_BOOT:-1}" = 1 ]; then
  boot_ev=$(logcat -b main -d -v brief -s AwAudioManagerPolicy:D 2>/dev/null | grep "HDMI Hotplug" | grep "portId=$PORT," | tail -n 1)
  case "$boot_ev" in
    *"connected=true"*) log "boot: cable ya conectado"; open_hdmi ;;
    *) log "boot: sin cable (o sin evento en el buffer)"
       # magcubicos se pone delante en el arranque (DIRECT_BOOT_AWARE) aunque el home sea otro.
       # Solo aqui, una vez al arrancar: si esta delante, lanzar HOME para que salga el home real.
       if [ "${HOME_ON_BOOT:-1}" = 1 ] && dumpsys activity activities 2>/dev/null | grep -m1 topResumedActivity | grep -q com.htc.magcubicos; then
         log "boot: magcubicos delante, lanzo HOME"
         am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null 2>&1
       fi ;;
  esac
fi

while true; do
  # -T 1: solo lineas nuevas. Si logcat muere, el bucle externo lo relanza.
  logcat -b main -T 1 -v brief -s AwAudioManagerPolicy:D 2>/dev/null | while read -r line; do
    case "$line" in
      *"HDMI Hotplug"*"portId=$PORT, connected=true"*)  state=1 ;;
      *"HDMI Hotplug"*"portId=$PORT, connected=false"*) state=0 ;;
      *) continue ;;
    esac
    now=$(date +%s)
    if [ "$state" = "$last_state" ] && [ $((now - last_ts)) -lt "$DEBOUNCE" ]; then
      log "rebote ignorado (state=$state)"
      continue
    fi
    last_state=$state; last_ts=$now
    if [ "$state" = 1 ]; then
      sleep 1
      open_hdmi
    else
      go_home
    fi
  done
  sleep 5
done
