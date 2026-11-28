#!/bin/sh
CERT_DIR="/etc/letsencrypt/live/theymademe.co.uk"
CONF_DIR="/etc/nginx/conf.d"

# Check if a real Let's Encrypt cert exists
if [ -f "$CERT_DIR/fullchain.pem" ] && [ -d "/etc/letsencrypt/archive/theymademe.co.uk" ]; then
    echo "SSL certificate found — using HTTPS config."
    cp "$CONF_DIR/ssl.conf.template" "$CONF_DIR/default.conf"
else
    echo "No SSL certificate yet — using HTTP-only config for bootstrap."
    cp "$CONF_DIR/http-only.conf.template" "$CONF_DIR/default.conf"

    # Background watcher: when certbot provisions the real cert, switch to SSL and reload
    (
        echo "Watching for Let's Encrypt certificate..."
        while true; do
            sleep 10
            if [ -f "$CERT_DIR/fullchain.pem" ] && [ -d "/etc/letsencrypt/archive/theymademe.co.uk" ]; then
                echo "Real certificate detected! Switching to HTTPS config..."
                cp "$CONF_DIR/ssl.conf.template" "$CONF_DIR/default.conf"
                sleep 2
                nginx -s reload
                echo "Nginx reloaded with SSL. Site is now serving HTTPS."
                break
            fi
        done
    ) &
fi

# Certbot runs in its own container and renews the certificate files on disk,
# but nginx keeps serving the old certificate from memory until it reloads.
# Reload every 6 hours so a renewed certificate goes live within hours of
# renewal, weeks before the old one expires. A reload is graceful (no dropped
# connections), and nginx keeps its running config if the new one is invalid.
(
    while true; do
        sleep 21600
        if nginx -t >/dev/null 2>&1; then
            nginx -s reload && echo "Periodic reload: any renewed certificate is now live."
        else
            echo "Periodic reload skipped: nginx config test failed."
        fi
    done
) &

# Run the default nginx entrypoint
exec /docker-entrypoint.sh "$@"
