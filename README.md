# 魔搭模型日报

这是一个 Linux 数据采集与分析课程项目。它通过[魔搭社区官方 OpenAPI](https://modelscope.cn/docs/openapi)读取下载榜、喜欢榜和最近更新榜，各取前 50 条，不下载模型权重。

## 快速运行

在 Ubuntu 24.04 下使用 Bash、jq、curl、awk、flock 和 Python 3。拉取请求执行离线检查。主分支测试通过后，已配置部署密钥的仓库可以自动发布到自己的服务器。

~~~bash
sudo apt-get install -y jq curl python3 util-linux shellcheck
bash tests/test.sh
export MS_BASE="$HOME/.local/share/model-daily"
bash bin/run.sh refresh
python3 -m http.server 8765 --bind 127.0.0.1 --directory "$MS_BASE/public"
~~~

访问 http://127.0.0.1:8765/ 查看日报。若接口要求认证，将 ops/settings.example.json 复制到 $MS_BASE/private/settings.json，按需填入令牌并设置文件权限为 600。保持配置文件在仓库外。可选填 DeepSeek 密钥生成摘要，缺少密钥时使用本地统计。

## 脚本流程

1. run.sh 使用 flock 互斥。fetch.sh 分页获取官方 JSON，validate.sh 检查数据完整性。
2. archive.sh 按模型 ID 合并当天三个榜单，保留各榜名次。verify.sh 检查独立分隔行、唯一性及 SHA-256。同一天重跑复用快照，跨日保留历史。
3. analyze.sh 和 rank.awk 计算连续两个自然日都入样的模型变化量。下载、喜欢两项取正增量，分别除以当日各自最大正增量并乘 60、40。分母为零时该项计零。七日均分只计算有得分的日期。计数差受采样间隔影响。
4. summary.py 生成速读，publish.sh 发布静态文件。mail.py 通过加密 SMTP 逐人投递。仅在 daily 模式、明确设置 send_enabled 为 true 且配置了收件人后发送，site_url 可填写自己的日报链接。

## 每日调度

在 UTC+8 的主机上，可用个人 crontab 配置下列规则。将路径改为本机绝对路径。只对外提供 public 子目录。

~~~text
40 7 * * * /bin/bash /path/to/model-daily/bin/run.sh daily
~~~

程序仅在任务执行期间运行。首日无可比较快照，变化量与热度显示为空。请遵守数据平台使用条款。


## 持续集成与部署

工作流位于 .github/workflows/daily.yml。提交到 main 或在 main 手动运行时，先执行 ShellCheck、前端语法检查和离线测试。部署只打包 bin、lib、web 三个目录。接收端用提交号区分版本，刷新成功后切换当前链接，保留三个历史版本。最后由 CI 比对已上线的网页文件和本次提交。

首次部署前在 GitHub Actions 的仓库 Secrets 中分别设置以下五项。不要把值写入代码或日志。

| 名称 | 内容 |
| --- | --- |
| MS_DEPLOY_HOST | SSH 主机名或 IP |
| MS_DEPLOY_USER | 非特权部署账号 |
| MS_DEPLOY_KEY | 专用部署私钥 |
| MS_KNOWN_HOSTS | 经过核验的 SSH 主机公钥记录 |
| MS_SITE_URL | HTTPS 站点完整根地址，包含访问子路径 |

ops 目录提供**新机示例**，账号、目录、站点前缀均为示例值。仅在空白的 UTC+8 Ubuntu 服务器上使用。安装 nginx、cron、openssh-server 和前述命令行依赖后，由管理员审阅并执行以下命令。请先确认账号名、目录、SSH 密钥和站点没有冲突。

~~~bash
sudo bash ops/install.sh /path/to/deploy.pub
~~~

将示例提供的 /etc/nginx/snippets/model-daily.conf 引用到目标 HTTPS 虚拟主机，执行 nginx -t 检查后再平滑重载。SSH 接收脚本仅允许部署指定格式的压缩包。服务在 releases 下运行时，自动将该目录的上级目录作为数据根目录，私有配置与发布版本独立保存。示例安装程序已配置每日 Cron，勿重复设置。

线上部署以运行账号的权限执行主分支代码。请限制写入权限，审查脚本和工作流变更。配置、课程成员信息、报告、演示视频和历史数据均在仓库外管理。
