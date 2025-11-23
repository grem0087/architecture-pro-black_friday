# mongo-sharding-repl-cache

* Запустить `./scripts/mongo-init.sh`, 
* Затем `http://localhost:8080/helloDoc/users`
* Затем в консоле `docker compose exec redis redis-cli`. Проверить появившиеся ключи `KEYS *`
<br>

Но можно по шагам:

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

### 3. Настраиваем первый шард и реплики

```shell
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
```

### 4. Настраиваем второй шард и реплики

```shell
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
```

### 5. Добавляем шарды к роутеру

Тут надо подождать 20-30 сек. пока шарды устаканятся и выберут первичную ноду. Если поспешить можно словить тонну артефактов :)

```shell
docker compose exec -T mongos_router mongosh --port 27020 --quiet <<MONGO
sh.addShard("shard1/shard1-a:27021,shard1-b:27022,shard1-c:27023");
sh.addShard("shard2/shard2-a:27031,shard2-b:27032,shard2-c:27033");
MONGO
```

### 6. Включаем шардинг для нашей БД

```shell
docker compose exec -T mongos_router mongosh --port 27020 --quiet <<MONGO
sh.enableSharding("somedb");
MONGO
```

### 7. Создаем коллекцию в БД

С шардированием hashed

```shell
docker compose exec -T mongos_router mongosh --port 27020 --quiet <<MONGO
sh.shardCollection("somedb.helloDoc", { "name": "hashed" });
MONGO
```

### 8. Наполняем коллекцию данными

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
docker compose exec -T mongos_router mongosh --port 27020 --quiet --eval "sh.status()"
```

```bash
docker compose exec -T mongos_router mongosh --port 27020 --quiet <<MONGO
use somedb
db.helloDoc.countDocuments()
MONGO
```
```bash
docker compose exec -T shard1-a mongosh --port 27018 --quiet <<MONGO
use somedb
db.helloDoc.countDocuments()
MONGO
```

```bash
docker compose exec -T shard2-a mongosh --port 27019 --quiet <<MONGO
use somedb
db.helloDoc.countDocuments()
MONGO
```

Проверить ключи редиса : <br>
В консоле `docker compose exec redis redis-cli`. Проверить появившиеся ключи `KEYS *`