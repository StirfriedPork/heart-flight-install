# 心动飞行棋 · Linux 安装包

**推荐：[签名自动更新版](AUTO.md)** · 一次安装，约每 10 分钟检查更新。以下是固定版本安装方式。

适用于已安装并启动 Docker Engine 和 Compose v2 的 Linux x86_64 主机。需预装 bash、curl、tar 和 sha256sum，TCP 8080 空闲。默认在全部网卡发布 8080，请先通过安全组限制访问来源。

使用 root 执行以下命令。无需 Git、GitHub 登录或 GHCR 令牌。

```bash
curl -fsSL --retry 3 https://github.com/StirfriedPork/heart-flight-install/releases/download/v1.0.0/install.sh -o /root/install-heart-flight-v1.sh && bash /root/install-heart-flight-v1.sh
```

脚本下载本版本的固定镜像包，校验 SHA-256 并导入本地 Docker，创建 heart-flight 容器并检查首页和健康接口。浏览器打开 http://服务器IP:8080 。应用无用户登录，公网使用建议通过 HTTPS 反代和访问控制。

配置文件位于 /opt/apps/heart-flight/compose.deploy.yaml。游戏数据存放在命名卷 heart-flight_flight-data。请勿删除数据卷。运行 docker logs --tail 50 heart-flight 排查启动错误。

离线时可手动下载 [安装包](https://github.com/StirfriedPork/heart-flight-install/releases/download/v1.0.0/heart-flight-offline-amd64.tar)，核对 SHA256SUMS 后解包运行 bash install-offline.sh。

这是固定版本的分发包，镜像含有游戏运行所需代码。软件包不随上游自动更新。
