#!/bin/bash
# WakeWord pipeline watchdog - runs every 10 min via Windows Task Scheduler "WakeWordWatchdog".
# - ensures AudioSet extraction is running or done (idempotent restart; shards deleted as processed)
# - heartbeats any active pipeline stage, warns on stalls (>30 min without log output)
# - removes its own scheduled task when /root/mww/PIPELINE_DONE appears
MWW="${WW_HOME:-/root/mww}"
LOG="${WW_WATCHDOG_LOG:-/mnt/c/src/Unsloth/WakeWordWork/watchdog.log}"
TASK=WakeWordWatchdog
SCHTASKS=/mnt/c/Windows/System32/schtasks.exe

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> "$LOG"; }
idle_min() { [ -f "$1" ] && echo $(( ( $(date +%s) - $(stat -c %Y "$1") ) / 60 )) || echo 999; }

# keep log bounded
if [ -f "$LOG" ] && [ "$(wc -l < "$LOG")" -gt 2000 ]; then
    tail -1000 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
fi

# 1) Whole pipeline finished? Self-delete the scheduled task.
if [ -f "$MWW/PIPELINE_DONE" ]; then
    log "PIPELINE_DONE present -> removing scheduled task $TASK"
    "$SCHTASKS" /Delete /TN "$TASK" /F >> "$LOG" 2>&1
    exit 0
fi

restart_extractor() {
    (cd "$MWW" && source .venv/bin/activate && \
     nohup bash -c 'python extract_audioset.py && touch AUDISET_DONE' >> extract_audioset.log 2>&1 &)
    sleep 5
    if pgrep -f extract_audioset.py >/dev/null; then log "restart OK"; else log "ERROR: extractor restart FAILED - check extract_audioset.log"; fi
}

# 2) AudioSet extraction stage: keep it alive until its done marker exists.
if [ ! -f "$MWW/AUDISET_DONE" ]; then
    alive=$(pgrep -f extract_audioset.py | wc -l)
    idle=$(idle_min "$MWW/extract_audioset.log")
    if [ "$alive" -eq 0 ]; then
        log "RESTART: extractor not running, AUDISET_DONE missing (log idle ${idle}m)"
        restart_extractor
    elif [ "$idle" -ge 30 ]; then
        log "WARN: extractor alive but log idle ${idle}m (stalled) -> kill + restart"
        pkill -f extract_audioset.py; sleep 2
        restart_extractor
    else
        clips=$(ls "$MWW/audioset_16k" 2>/dev/null | wc -l)
        log "OK: extractor running. clips=$clips log_idle=${idle}m"
    fi
fi

# 3) Pipeline driver: relaunch if no stage process and not given up.
if [ ! -f "$MWW/.markers/GAVEUP" ]; then
    driver=$(pgrep -f 'run_pipeline.sh' | wc -l)
    workers=$(pgrep -f 'convert_fma|gen_samples|gen_features|model_train_eval' | wc -l)
    if [ "$driver" -eq 0 ] && [ "$workers" -eq 0 ]; then
        if [ -f "$MWW/AUDISET_DONE" ]; then
            log "RESTART: no pipeline stage running -> launching run_pipeline.sh"
            (cd "$MWW" && nohup bash run_pipeline.sh >/dev/null 2>&1 &)
            sleep 5
            pgrep -f run_pipeline.sh >/dev/null && log "driver launched OK" || log "ERROR: driver launch FAILED - check pipeline.log"
        else
            log "WAIT: pipeline deferred until extraction done"
        fi
    else
        latest=$(ls -t "$MWW"/pipeline.log "$MWW"/extract_audioset.log 2>/dev/null | head -1)
        idle=$(idle_min "${latest:-/nonexistent}")
        if [ "$idle" -ge 30 ]; then
            log "WARN: pipeline stage alive but log idle ${idle}m -> kill + relaunch (resume-safe)"
            pkill -f 'model_train_eval|gen_features|gen_samples|convert_fma' 2>/dev/null
            pkill -f run_pipeline.sh 2>/dev/null
            sleep 2
            (cd "$MWW" && nohup bash run_pipeline.sh >/dev/null 2>&1 &)
        else
            stage=$(pgrep -af 'convert_fma|gen_samples|gen_features|model_train_eval' | grep -oE 'convert_fma|gen_samples|gen_features|model_train_eval' | head -1)
            log "OK: pipeline active stage=${stage:-starting} log_idle=${idle}m"
        fi
    fi
else
    log "GAVEUP marker present - human intervention needed; watchdog idle."
fi

# 4) Disk sanity.
free_gb=$(df -BG --output=avail "$MWW" 2>/dev/null | tail -1 | tr -dc '0-9')
if [ -n "$free_gb" ] && [ "$free_gb" -lt 5 ]; then log "WARN: low disk: ${free_gb}GB free under $MWW"; fi
exit 0
