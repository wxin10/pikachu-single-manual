# Pikachu 单容器靶场

这个目录已经包含本地 `pikachu/` 源码，可以直接构建 Docker 单容器镜像，不需要再拉取源码，也不需要 `docker-compose`。

本方案面向 CTF 平台单容器部署，容器内集成：

- Apache
- PHP
- MariaDB

容器启动后会自动：

- 初始化 MariaDB 数据目录（首次启动时）
- 启动 MariaDB
- 等待数据库 ready
- 创建 `pikachu` 数据库
- 创建 `pikachu / pikachu` 数据库用户并授权
- 自动修正：
  - `/var/www/html/inc/config.inc.php`
  - `/var/www/html/pkxss/inc/config.inc.php`
- 输出日志提醒你手动访问 `/install.php`

容器不会自动访问 `/install.php`，需要你自己手动初始化。

## 项目目录结构

```text
.
├── .dockerignore
├── Dockerfile
├── README.md
├── docker-entrypoint.sh
└── pikachu
    ├── assets
    ├── inc
    ├── pkxss
    ├── vul
    ├── index.php
    └── install.php
```

## 当前目录状态

当前工作目录已经有 `./pikachu/`，所以可以直接构建：

```bash
docker build -t pikachu-single:manual .
```

如果你把这个项目复制到别的网络环境较差的机器，建议直接整目录打包带过去，而不是在 Docker 构建阶段联网拉源码。

## 构建镜像

```bash
docker build -t pikachu-single:manual .
```

## 启动容器

```bash
docker run -d --name pikachu-single -p 8080:80 pikachu-single:manual
```

如果你希望数据库目录持久化，可以额外挂载：

```bash
docker run -d --name pikachu-single -p 8080:80 -v pikachu-mysql:/var/lib/mysql pikachu-single:manual
```

## 浏览器访问地址

首次启动后，先访问：

```text
http://127.0.0.1:8080/install.php
```

## 手动初始化方法

1. 打开 `http://127.0.0.1:8080/install.php`
2. 点击页面里的安装/初始化按钮
3. 初始化完成后，访问首页

初始化完成后访问：

```text
http://127.0.0.1:8080/
```

## pkxss 说明

入口脚本也会同步修正 `pkxss/inc/config.inc.php` 的数据库连接信息。

如果你后续需要单独初始化 `pkxss`，可以手动访问：

```text
http://127.0.0.1:8080/pkxss/pkxss_install.php
```

## 常见排查命令

查看容器：

```bash
docker ps
```

查看日志：

```bash
docker logs -f pikachu-single
```

进入容器：

```bash
docker exec -it pikachu-single /bin/bash
```

停止并删除容器：

```bash
docker rm -f pikachu-single
```

查看配置文件是否已被入口脚本改写：

```bash
docker exec -it pikachu-single sh -c "sed -n '1,20p' /var/www/html/inc/config.inc.php && echo && sed -n '1,20p' /var/www/html/pkxss/inc/config.inc.php"
```

## 网络不好时如何处理

本目录已经包含 `./pikachu/`，当前这套方案本身就避免了在 Dockerfile 构建阶段 `git clone`。

如果你需要搬运到另一台机器，推荐这样做：

1. 直接复制整个项目目录
2. 或者先打包再传输：

```bash
tar -czf pikachu-single-project.tar.gz .
```

在目标机器解压后再执行：

```bash
docker build -t pikachu-single:manual .
```

## 适用场景

这个方案适合：

- CTF 平台单容器部署
- 本地训练环境快速启动
- 网络不稳定时，先准备本地源码再构建镜像
