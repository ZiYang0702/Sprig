# 发布「任务」

从 1.2 起，客户端通过个人仓库最新正式版附件 `appcast.xml` 查找更新。只上传 DMG 会中断自动更新。

## 从 GitHub 发布

仓库所有者和有写权限的协作者都可以[手动运行工作流](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow)。不需要在自己的电脑上安装 Xcode、接收私钥或等待原签名 Mac 在线。

1. 将要发布的改动合入 `main`。在 [scripts/version.json](../scripts/version.json) 中递增 `version` 和整数 `build`，保留 `publicKey`。例如从 1.3、5 升级到 1.3.1、6。
2. 添加对应的发行说明，例如 `releases/v1.3.1.md`。可参考 [1.3 的说明](../releases/v1.3.md)。把这两个文件也提交到 `main`。
3. 打开 [Actions → 发布任务](https://github.com/ZiYang0702/Sprig/actions/workflows/release.yml)，点 **Run workflow**，选择 `main`。默认只构建并试签，不改动最新版本。试跑也可以用已经发布过的版本号。默认使用标准 Apple 芯片运行器 `macos-15`。若长时间排队，可切换到标准 Intel 运行器 `macos-26-intel`。两者都会生成通用安装包。
4. 正式发版时勾选 **正式发布到 GitHub Releases 并推送自动更新**，再点 **Run workflow**。等待 `build` 和 `release` 都成功。工作流会构建通用 DMG，签名并发布 `Sprig.dmg`、`Sprig.dmg.sha256`、`appcast.xml`。发布期间若 `main` 又有变动，请确认最新提交后重新运行。
5. 在[最新发布页](https://github.com/ZiYang0702/Sprig/releases/latest)核对版本号和三个附件。在旧版上右键菜单栏图标，选择「检查更新…」，确认能检测到新版本。

## 签名与权限

构建在只读任务中执行。签名任务使用另一个 GitHub 托管的 Mac，只有 `main` 能使用 `sparkle-release` 环境。签名工具从标准输入读取环境密钥 `SPARKLE_PRIVATE_KEY`。请勿把私钥写入源码、日志或附件。

能修改 `main` 的人也能修改签名工作流，因此只应向可信协作者开放写权限。新增维护者时，请先查看 [GitHub 的密钥安全说明](https://docs.github.com/en/actions/reference/security/secure-use)。如果将来需要每次发版都经审批，可在环境中添加审核人。

Sparkle 更新签名用于让已安装的应用验证后续版本。Apple Developer ID 签名和公证是另外的步骤，本工作流没有配置这两项。

## 使用原签名 Mac 发布

1. 在原签名 Mac 上用 GitHub CLI 登录个人账号。更新签名密钥在登录钥匙串的 Sparkle 账户 `ZiYang0702.Sprig` 中。按 [Sparkle 官方说明](https://sparkle-project.org/documentation/#2-set-up-code-signing) 单独保管密钥备份，不要把私钥放入仓库、日志或发布包。旧客户端依赖已嵌入的公钥。
2. 递增 `scripts/version.json` 中的 `version` 与整数 `build`，保留 `publicKey`。编写 `releases/v<版本>.md`。
3. 按 README 构建和验证。运行 `npm run release:prepare` 在本地生成通用 DMG、SHA-256 文件和已签名的更新清单。此命令不发布。
4. 将已验证的提交推到 `ZiYang0702/Sprig` 的 `main`，确认工作区干净。运行 `npm run release` 重新构建、签名并公开发布。脚本会检查仓库所有者、提交和版本，并把三个附件一起发布到同一个最新版本。
5. 打开 [最新版](https://github.com/ZiYang0702/Sprig/releases/latest)，确认三个附件都能下载。用上一个支持自动更新的版本检查并安装，核实重启后的版本和本地任务。
