#!/bin/sh
# Replaces SonarQube's default admin/admin with the devsbx password, so the first sign-in asks for no change.
# Does nothing when SonarQube is not running or the password is already changed.
set -eu

url=http://sbx-sonarqube:9000

# curl exit code 6: the name does not resolve, so the container is not running.
reached=0
curl -s -o /dev/null --connect-timeout 2 "$url" || reached=$?

if [ "$reached" -eq 6 ]; then
    echo "sonarqube: not running, skipped"
    exit 0
fi

tries=0
until curl -fs "$url/api/system/status" | grep -q '"status":"UP"'; do
    tries=$((tries + 1))
    if [ "$tries" -ge 60 ]; then
        echo "sonarqube: not up after 5 minutes" >&2
        exit 1
    fi
    sleep 5
done

status=$(curl -s -o /dev/null -w '%{http_code}' -u admin:admin -X POST "$url/api/users/change_password" \
    --data-urlencode login=admin --data-urlencode previousPassword=admin --data-urlencode "password=$SONARQUBE_ADMIN_PASSWORD")

case "$status" in
    204) echo "sonarqube: admin password set" ;;
    401) echo "sonarqube: admin password already set" ;;
    *) echo "sonarqube: changing the admin password answered HTTP $status" >&2; exit 1 ;;
esac
