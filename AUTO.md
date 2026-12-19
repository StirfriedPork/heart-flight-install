# 自动更新版 · Linux x86_64

以 root 在已有 Docker Engine、Compose v2、systemd、Bash、curl、OpenSSL、flock、sha256sum 的主机上执行。需能访问 GitHub Releases 及其下载域名。安装器不修改防火墙，默认监听所有网卡的 TCP 8080，请先限制访问来源。建议在受支持的 Linux 发行版上使用。

```bash
curl -fsSL --retry 3 https://raw.githubusercontent.com/StirfriedPork/heart-flight-install/8bcb48a34d86e3eff7103a833450e6c372aab362/auto.sh -o /root/flight-auto.sh && echo '5385270f702ee552c4d23a7798cb20babe79f454f5daa80657aa604bdc126d00  /root/flight-auto.sh' | sha256sum -c - && bash /root/flight-auto.sh
```

- 首次安装或从本仓库 v1.0.0 原始离线安装脚本升级。其他方式安装的实例请先备份并检查数据卷和端口，避免并行部署。首次运行需要下载完整镜像。
- 安装器使用内置公钥验证版本清单，随后校验镜像 SHA-256。服务器无需任何 GitHub 凭据，也不执行下载包里的安装脚本。更新器自身固定在上述版本，换公钥时需单独升级。
- systemd 约每 10 分钟检查一次。新版本验证通过后才替换应用。下载失败保留当前服务。若新版本无法启动或未通过健康检查，恢复上一版 Compose 配置与镜像，隔离失败版本，后续更高版本仍可部署。
- 配置位于 /opt/apps/heart-flight/compose.deploy.yaml，工作目录为同路径的 .updates。自动回滚仅恢复应用版本，不能撤销数据库变更。单实例替换期间可能短暂中断。请按期备份数据，勿删除上一个镜像或命名卷。旧镜像会占用磁盘，使用 docker system df 查看。
- 公开镜像包含可读取的运行代码。来源必须可信。安装后用两台设备通过同一服务器地址验证建房和加入。

## 运维命令（按需逐条执行）

| 操作 | 命令 |
|---|---|
| 查看更新计划 | `systemctl list-timers heart-flight-update.timer` |
| 查看日志 | `journalctl -u heart-flight-update.service -n 60 --no-pager` |
| 立即检查 | `systemctl start heart-flight-update.service` |
| 验收 | `curl -fsS http://127.0.0.1:8080/health` |
| 暂停更新 | `systemctl disable --now heart-flight-update.timer` |
| 恢复更新 | `systemctl enable --now heart-flight-update.timer` |
| 回退上个版本 | `bash /opt/apps/heart-flight/.updates/runner rollback` |
| 主动重试隔离版本 | `bash /opt/apps/heart-flight/.updates/runner retry` |

首次安装没有旧版本可回退。回退后如不希望继续更新，暂停定时器。旧版离线包仍在 v1.0.0 Release 中。
