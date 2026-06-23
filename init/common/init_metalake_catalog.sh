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

GRAVITINO_API="http://gravitino:8090/api"
CURL_AUTH="-u gravitinoadmin:dummy"

response=$(curl ${CURL_AUTH} "${GRAVITINO_API}/metalakes/demoMetalake")
if echo "$response" | grep -q "\"code\":0"; then
  true
else
  response=$(curl ${CURL_AUTH} -X POST -H "Content-Type: application/json" -d '{"name":"demoMetalake","comment":"comment","properties":{}}' "${GRAVITINO_API}/metalakes")
  if echo "$response" | grep -q "\"code\":0"; then
    true
  else
    echo "Metalake demoMetalake create failed"
    exit 1
  fi
fi

# --- catalog_hive (only when HIVE_HOST_IP is set) ---
if [ -n "${HIVE_HOST_IP}" ]; then
  response=$(curl ${CURL_AUTH} "${GRAVITINO_API}/metalakes/demoMetalake/catalogs/catalog_hive")
  if echo "$response" | grep -q "\"code\":0"; then
    true
  else
    response=$(curl ${CURL_AUTH} -X POST -H "Content-Type: application/json" -d '{"name":"catalog_hive","type":"RELATIONAL", "provider":"hive", "comment":"comment","properties":{"metastore.uris":"thrift://'"${HIVE_HOST_IP}"':9083" }}' "${GRAVITINO_API}/metalakes/demoMetalake/catalogs")
    if echo "$response" | grep -q "\"code\":0"; then
      true
    else
      echo "catalog_hive create failed"
      exit 1
    fi
  fi
else
  echo "Skipping catalog_hive (HIVE_HOST_IP not set)"
fi

# --- catalog_postgres (always created — postgresql service expected in every stack) ---
response=$(curl ${CURL_AUTH} "${GRAVITINO_API}/metalakes/demoMetalake/catalogs/catalog_postgres")
if echo "$response" | grep -q "\"code\":0"; then
  true
else
  response=$(curl ${CURL_AUTH} -X POST -H "Accept: application/vnd.gravitino.v1+json" -H "Content-Type: application/json" -d '{ "name":"catalog_postgres", "type":"RELATIONAL", "provider":"jdbc-postgresql", "comment":"comment", "properties":{ "jdbc-url":"jdbc:postgresql://postgresql/db", "jdbc-user":"postgres", "jdbc-password":"postgres", "jdbc-database":"db", "jdbc-driver": "org.postgresql.Driver" } }' "${GRAVITINO_API}/metalakes/demoMetalake/catalogs")
  if echo "$response" | grep -q "\"code\":0"; then
    true
  else
    echo "catalog_postgres create failed"
    exit 1
  fi
fi

# --- catalog_mysql (only when MYSQL_HOST_IP is set) ---
if [ -n "${MYSQL_HOST_IP}" ]; then
  response=$(curl ${CURL_AUTH} "${GRAVITINO_API}/metalakes/demoMetalake/catalogs/catalog_mysql")
  if echo "$response" | grep -q "\"code\":0"; then
    true
  else
    response=$(curl ${CURL_AUTH} -X POST -H "Accept: application/vnd.gravitino.v1+json" -H "Content-Type: application/json" -d '{ "name":"catalog_mysql", "type":"RELATIONAL", "provider":"jdbc-mysql", "comment":"comment", "properties":{ "jdbc-url":"jdbc:mysql://'"${MYSQL_HOST_IP}"':3306", "jdbc-user":"mysql", "jdbc-password":"mysql", "jdbc-driver": "com.mysql.cj.jdbc.Driver" } }' "${GRAVITINO_API}/metalakes/demoMetalake/catalogs")
    if echo "$response" | grep -q "catalog_mysql"; then
      true
    else
      echo "Catalog catalog_mysql create failed"
      exit 1
    fi
  fi
else
  echo "Skipping catalog_mysql (MYSQL_HOST_IP not set)"
fi

# --- catalog_iceberg (needs both HIVE_HOST_IP and MYSQL_HOST_IP) ---
if [ -n "${HIVE_HOST_IP}" ] && [ -n "${MYSQL_HOST_IP}" ]; then
  response=$(curl ${CURL_AUTH} "${GRAVITINO_API}/metalakes/demoMetalake/catalogs/catalog_iceberg")
  if echo "$response" | grep -q "\"code\":0"; then
    true
  else
    response=$(curl ${CURL_AUTH} -X POST -H "Accept: application/vnd.gravitino.v1+json" -H "Content-Type: application/json" -d '{ "name":"catalog_iceberg", "type":"RELATIONAL", "provider":"lakehouse-iceberg", "comment":"comment", "properties":{ "uri":"jdbc:mysql://'"${MYSQL_HOST_IP}"':3306/db", "catalog-backend":"jdbc", "warehouse":"hdfs://'"${HIVE_HOST_IP}"':9000/user/iceberg/warehouse/", "jdbc-user":"mysql", "jdbc-password":"mysql", "jdbc-driver":"com.mysql.cj.jdbc.Driver"} }' "${GRAVITINO_API}/metalakes/demoMetalake/catalogs")
    if echo "$response" | grep -q "\"code\":0"; then
      true
    else
      echo "create catalog_iceberg failed"
      exit 1
    fi
  fi
else
  echo "Skipping catalog_iceberg (requires HIVE_HOST_IP and MYSQL_HOST_IP)"
fi
