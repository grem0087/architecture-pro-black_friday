# mongo-sharding

## Как запустить

### 1. Запускаем mongodb и приложение

```shell
docker compose up -d
```

### 2. Настраиваем config-server

```shell
docker compose exec -T configSrv mongosh --port 27017 --quiet <<MONGO
rs.initiate({
  _id: "config_server",
  configsvr: true,
  members: [
    { _id: 0, host: "configSrv:27017" }
  ]
});
MONGO
```

### 3. Настраиваем первый шард

```shell
docker compose exec -T shard1 mongosh --port 27018 --quiet <<MONGO
rs.initiate({
  _id: "shard1",
  members: [
    { _id: 0, host: "shard1:27018" }
  ]
});
MONGO
```

### 3. Настраиваем второй шард

```shell
docker compose exec -T shard2 mongosh --port 27019 --quiet <<MONGO
rs.initiate({
  _id: "shard2",
  members: [
    { _id: 0, host: "shard2:27019" }
  ]
});
MONGO
```

### 4. Добавляем шарды к роутеру

```shell
docker compose exec -T mongos_router mongosh --port 27020 --quiet <<MONGO
sh.addShard("shard1/shard1:27018");
sh.addShard("shard2/shard2:27019");
MONGO
```

### 5. Включаем шардинг для нашей БД

```shell
docker compose exec -T mongos_router mongosh --port 27020 --quiet <<MONGO
sh.enableSharding("somedb");
MONGO
```

### 6. Создаем коллекцию в БД

```shell
docker compose exec -T mongos_router mongosh --port 27020 --quiet <<MONGO
sh.shardCollection("somedb.helloDoc", { "name": "hashed" });
MONGO
```

### 7. Наполняем коллекцию данными

```shell
docker compose exec -T mongos_router mongosh --port 27020 --quiet <<MONGO
use somedb
for(var i = 0; i < 1000; i++) {
  db.helloDoc.insertOne({age: i, name: "ly" + i});
}
MONGO
```

### 8. Команды для проверки:

```bash
docker compose exec -T mongos_router mongosh --port 27020 --quiet <<MONGO
use somedb
db.helloDoc.countDocuments()
MONGO
```
```bash
docker compose exec -T shard1 mongosh --port 27018 --quiet <<MONGO
use somedb
db.helloDoc.countDocuments()
MONGO
```

```bash
docker compose exec -T shard2 mongosh --port 27019 --quiet <<MONGO
use somedb
db.helloDoc.countDocuments()
MONGO
```