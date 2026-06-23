#!/bin/bash
#
# Licensed to the Apache Software Foundation (ASF) under one
# or more contributor license agreements.  See the NOTICE file
# distributed with this work for additional information
# regarding copyright ownership.  The ASF licenses this file
# to you under the Apache License, Version 2.0 (the
# "License"); you may not use this file except in compliance
# with the License.  You may obtain a copy of the License at
#
#  http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing,
# software distributed under the License is distributed on an
# "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
# KIND, either express or implied. See the License for the
# specific language governing permissions and limitations
# under the License.
#

set -u

# Bring up Ranger Admin (and optionally UserSync) on the XDP custom image
# (191579300362.dkr.ecr.us-east-1.amazonaws.com/acceldata/xdp/dp/ranger).
# That image's bundled /home/ranger/scripts/ranger.sh never starts usersync
# but unconditionally checks RANGER_USERSYNC_PID and exits 1 — so we replace
# it here. Whether usersync runs is governed by ranger.usersync.enabled in
# the overlaid ranger-ugsync-site.xml.

RANGER_HOME="${RANGER_HOME:-/opt/ranger}"
RANGER_INIT_DIR="${RANGER_INIT_DIR:-/tmp/ranger}"

ADMIN_SETUP_DONE_FILE="${RANGER_HOME}/.adminSetupDone"
USERSYNC_SETUP_DONE_FILE="${RANGER_HOME}/.usersyncSetupDone"
OVERLAY_SITE_XML="${RANGER_INIT_DIR}/ranger-ugsync-site.xml"

export HADOOP_HOME="${HADOOP_HOME:-${RANGER_HOME}/usersync}"

# Reads <value> for a given <name> from a Ranger site XML. Returns empty string
# if not found. Tolerant of whitespace; not a full XML parser.
read_xml_property() {
    local file="$1"
    local prop="$2"
    [ -f "$file" ] || return 0
    awk -v p="$prop" '
        /<property>/ { in_prop = 1; name = ""; value = "" }
        in_prop && match($0, /<name>[^<]*<\/name>/) {
            n = substr($0, RSTART + 6, RLENGTH - 13)
            gsub(/^[ \t]+|[ \t]+$/, "", n)
            name = n
        }
        in_prop && match($0, /<value>[^<]*<\/value>/) {
            v = substr($0, RSTART + 7, RLENGTH - 15)
            value = v
        }
        /<\/property>/ {
            if (name == p) { print value; exit }
            in_prop = 0
        }
    ' "$file"
}

if [ ! -e "${ADMIN_SETUP_DONE_FILE}" ]; then
    cd "${RANGER_HOME}/admin" || exit 1
    if ./setup.sh; then
        echo "Ranger Admin setup completed."
        touch "${ADMIN_SETUP_DONE_FILE}"
    else
        echo "Ranger Admin Setup Script didn't complete proper execution."
        exit 1
    fi
fi

if [ ! -e "${USERSYNC_SETUP_DONE_FILE}" ] || [ ! -d "${RANGER_HOME}/usersync/conf" ]; then
    cd "${RANGER_HOME}/usersync" || exit 1
    sed -i "s|^POLICY_MGR_URL[[:space:]]*=.*|POLICY_MGR_URL = http://localhost:6080|g" install.properties
    if ./setup.sh; then
        echo "Ranger UserSync setup completed."
        touch "${USERSYNC_SETUP_DONE_FILE}"
    else
        echo "Ranger UserSync Setup Script didn't complete proper execution."
        exit 1
    fi
fi

if [ -f "${OVERLAY_SITE_XML}" ] && [ -d "${RANGER_HOME}/usersync/conf" ]; then
    cp -f "${OVERLAY_SITE_XML}" "${RANGER_HOME}/usersync/conf/ranger-ugsync-site.xml"
    echo "Applied UserSync site XML from ${OVERLAY_SITE_XML}"
fi

cd "${RANGER_HOME}/admin" && ./ews/ranger-admin-services.sh start

USERSYNC_ENABLED="$(read_xml_property "${RANGER_HOME}/usersync/conf/ranger-ugsync-site.xml" ranger.usersync.enabled)"
USERSYNC_ENABLED="$(echo "${USERSYNC_ENABLED:-false}" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')"

if [ "${USERSYNC_ENABLED}" = "true" ]; then
    echo "ranger.usersync.enabled=true; starting Ranger UserSync."
    cd "${RANGER_HOME}/usersync" && ./ranger-usersync-services.sh start
else
    echo "ranger.usersync.enabled=${USERSYNC_ENABLED}; skipping UserSync start."
fi

status=0
while [ $status -ne 1 ]; do
    status=$(curl -iv -u admin:rangerR0cks! -H "Content-Type: application/json" -X GET http://127.0.0.1:6080/service/public/v2/api/service 2> /dev/null | grep -c '200 OK')

    if [ "$status" -ne '1' ]; then
        sleep 5
    fi
done

curl -iv -u admin:rangerR0cks! -d @/tmp/ranger/hiveDev.json -H "Content-Type: application/json" -X POST http://127.0.0.1:6080/service/public/v2/api/service
curl -iv -u admin:rangerR0cks! -d @/tmp/ranger/hdfsDev.json -H "Content-Type: application/json" -X POST http://127.0.0.1:6080/service/public/v2/api/service
curl -iv -u admin:rangerR0cks! -H "Content-Type: application/json" -X DELETE http://localhost:6080/service/plugins/policies/1
curl -iv -u admin:rangerR0cks! -H "Content-Type: application/json" -X DELETE http://localhost:6080/service/plugins/policies/3
curl -iv -u admin:rangerR0cks! -H "Content-Type: application/json" -X DELETE http://localhost:6080/service/plugins/policies/4

# Keep the container alive by watching whichever Ranger daemons are supposed
# to be running. If a watched daemon dies, exit non-zero so docker's restart
# policy kicks in.
RANGER_ADMIN_PID=$(ps -ef | grep -v grep | grep -i 'org.apache.ranger.server.tomcat.EmbeddedServer' | awk '{print $2}')
if [ -z "${RANGER_ADMIN_PID}" ]; then
    echo "Ranger Admin process not found after start."
    exit 1
fi

RANGER_USERSYNC_PID=""
if [ "${USERSYNC_ENABLED}" = "true" ]; then
    RANGER_USERSYNC_PID=$(ps -ef | grep -v grep | grep -i 'org.apache.ranger.unixusersync.process.UnixAuthenticationService' | awk '{print $2}')
    if [ -z "${RANGER_USERSYNC_PID}" ]; then
        echo "Ranger UserSync process not found after start (but enabled=true)."
        exit 1
    fi
fi

echo "Watching Ranger Admin pid=${RANGER_ADMIN_PID}${RANGER_USERSYNC_PID:+, UserSync pid=${RANGER_USERSYNC_PID}}"
while true; do
    if ! kill -0 "${RANGER_ADMIN_PID}" 2>/dev/null; then
        echo "Ranger Admin process exited."
        exit 1
    fi
    if [ -n "${RANGER_USERSYNC_PID}" ] && ! kill -0 "${RANGER_USERSYNC_PID}" 2>/dev/null; then
        echo "Ranger UserSync process exited."
        exit 1
    fi
    sleep 5
done
