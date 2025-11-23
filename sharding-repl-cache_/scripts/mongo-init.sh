#!/bin/bash

echo "=== Инициализация MongoDB  ==="
echo ""

echo "Шаг 1: Инициализация Config Server..."
docker compose exec -T configSrv mongosh --port 27017 --quiet <<MONGO
rs.initiate({
  _id: "config_server",
  configsvr: true,
  members: [
    { _id: 0, host: "configSrv:27017" }
  ]
});
MONGO

echo "Шаг 2: Инициализация Shard 1 "
docker compose exec -T shard1-a mongosh --port 27021 --quiet <<MONGO
rs.initiate({
  _id: "shard1",
  members: [
    { _id: 0, host: "shard1-a:27021" },
    { _id: 1, host: "shard1-b:27022" },
    { _id: 2, host: "shard1-c:27023" }
  ]
});
MONGO

echo "Шаг 3: Инициализация Shard 2"
docker compose exec -T shard2-a mongosh --port 27031 --quiet <<MONGO
rs.initiate({
  _id: "shard2",
  members: [
    { _id: 0, host: "shard2-a:27031" },
    { _id: 1, host: "shard2-b:27032" },
    { _id: 2, host: "shard2-c:27033" }
  ]
});
MONGO

echo "Шаг 4: Ожидание выбора PRIMARY в replica sets (40 секунд)..."
sleep 40

echo "Шаг 5: Добавление шард"
docker compose exec -T mongos_router mongosh --port 27020 --quiet <<MONGO
sh.addShard("shard1/shard1-a:27021,shard1-b:27022,shard1-c:27023");
sh.addShard("shard2/shard2-a:27031,shard2-b:27032,shard2-c:27033");
MONGO

echo "Шаг 6: Включение шардирования для бд"
docker compose exec -T mongos_router mongosh --port 27020 --quiet <<MONGO
sh.enableSharding("somedb");
MONGO

echo "Шаг 7: Создание коллекции"
docker compose exec -T mongos_router mongosh --port 27020 --quiet <<MONGO
sh.shardCollection("somedb.helloDoc", { "name": "hashed" });
MONGO

echo "Шаг 8: Заполнение данными"
docker compose exec -T mongos_router mongosh --port 27020 --quiet <<MONGO
use somedb
for(var i = 0; i < 1000; i++) {
  db.helloDoc.insertOne({age: i, name: "ly" + i});
}
MONGO
echo "✓ Вставлено 1000 документов"
echo ""

echo ""
echo "Документов в Shard 1 :"
docker compose exec -T shard1-a mongosh --port 27021 --quiet <<MONGO
use somedb
db.helloDoc.countDocuments()
MONGO

echo ""
echo "Документов в Shard 2 :"
docker compose exec -T shard2-a mongosh --port 27031 --quiet <<MONGO
use somedb
db.helloDoc.countDocuments()
MONGO

echo ""
echo "Статус системы вцелом"
echo ""
docker compose exec -T mongos_router mongosh --port 27020 --quiet --eval "sh.status()"
