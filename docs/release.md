# 发布「任务」

从 1.2 起，客户端通过个人仓库最新正式版附件 `appcast.xml` 查找更新。只上传 DMG 会中断自动更新。

1. 在原签名 Mac 上用 GitHub CLI 登录个人账号。更新签名密钥在登录钥匙串的 Sparkle 账户 `ZiYang0702.Sprig` 中。按 [Sparkle 官方说明](https://sparkle-project.org/documentation/#2-set-up-code-signing) 单独保管密钥备份，不要把私钥放入仓库、日志或发布包。旧客户端依赖已嵌入的公钥。
2. 递增 `scripts/version.json` 中的 `version` 与整数 `build`，保留 `publicKey`。编写 `releases/v<版本>.md`。
3. 按 README 构建和验证。运行 `npm run release:prepare` 在本地生成通用 DMG、SHA-256 文件和已签名的更新清单。此命令不发布。
4. 将已验证的提交推到 `ZiYang0702/Sprig` 的 `main`，确认工作区干净。运行 `npm run release` 重新构建、签名并公开发布。脚本会检查仓库所有者、提交和版本，并把三个附件一起发布到同一个最新版本。
5. 打开 [最新版](https://github.com/ZiYang0702/Sprig/releases/latest)，确认三个附件都能下载。用上一个支持自动更新的版本检查并安装，核实重启后的版本和本地任务。
