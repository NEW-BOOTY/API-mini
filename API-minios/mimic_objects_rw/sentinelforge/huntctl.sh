# /*
# * Copyright © 2026 Devin B. Royal. All Rights Reserved.
# */

#!/bin/bash
PIDFILE="$HOME/sentinelforge/api.pid"
LOGFILE="$HOME/sentinelforge/logs/api.log"

case "$1" in
    start)
        if [ -f "$PIDFILE" ] && kill -0 $(cat "$PIDFILE") 2>/dev/null; then
            echo "Already running"
            exit 1
        fi
        cd "$HOME/sentinelforge/platform/api"
        nohup python3 -m uvicorn app:app --host 127.0.0.1 --port 8000 > "$LOGFILE" 2>&1 &
        echo $! > "$PIDFILE"
        echo "SentinelForge API started (pid $(cat $PIDFILE))"
        ;;
    stop)
        if [ -f "$PIDFILE" ]; then
            kill $(cat "$PIDFILE") && rm "$PIDFILE"
            echo "Stopped"
        else
            echo "Not running"
        fi
        ;;
    status)
        if [ -f "$PIDFILE" ] && kill -0 $(cat "$PIDFILE") 2>/dev/null; then
            echo "Running (pid $(cat $PIDFILE))"
        else
            echo "Stopped"
        fi
        ;;
    *)
        echo "Usage: $0 {start|stop|status}"
        exit 1
        ;;
esac

# /* End Copyright */
