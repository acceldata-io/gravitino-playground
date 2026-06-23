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
# KIND, either express or implied.  See the License for the
# specific language governing permissions and limitations
# under the License.
#

trino_user="${TRINO_USER:-trino}"
trino_cli_user_opts=(--user "${trino_user}")

if [ "${TRINO_STANDALONE:-false}" = "true" ] || [ "${TRINO_STANDALONE:-false}" = "1" ]; then
  sh /tmp/common/init_metalake_catalog.sh
  /etc/trino/update-trino-conf.sh
  nohup /usr/lib/trino/bin/run-trino &
  tail -f /dev/null
  exit 0
fi

sh /tmp/common/init_metalake_catalog.sh

/etc/trino/update-trino-conf.sh
nohup /usr/lib/trino/bin/run-trino &

counter=0
while [ $counter -le 240 ]; do
  counter=$((counter + 1))
trino_ready=$(trino "${trino_cli_user_opts[@]}" --execute "SHOW CATALOGS LIKE 'catalog_hive'" | grep "catalog_hive" | wc -l)
  if [ "$trino_ready" -eq 0 ]; then
    echo "Wait for the initialization of services"
    sleep 5
  else
    trino "${trino_cli_user_opts[@]}" --execute "create schema catalog_hive.sales with (location = 'hdfs://hive:9000/user/hive/warehouse/sales.db');"
    echo "Import the data of the Hive warehouse"
    trino "${trino_cli_user_opts[@]}" </tmp/trino/init.sql
    echo "Import ends"

    # persist the container
    tail -f /dev/null
  fi
done
exit 1
