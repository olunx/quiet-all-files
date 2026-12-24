# Quiet（显示所有文件）

在 [Quiet](https://github.com/s1dashu/quiet-md) 正式版上加一个补丁：侧栏列出文件夹里的所有文件，PDF、Office 等直接在窗口里预览。

## 云端编译（推荐）

GitHub Actions 每周一检查 Quiet 的新正式版，有新版就在云端 Mac 上打补丁、编译，发布到本仓库的 Releases。
Mac 上安装和更新都是这一行，不需要 Rust 和 Xcode：

```sh
curl -fsSL https://raw.githubusercontent.com/olunx/quiet-all-files/main/install.sh | bash
```

想立刻编译：仓库页 Actions → build → Run workflow。
云端 Mac 繁忙时会自动换一种机型再排；两种都排不到，下周一会再试，也可以手动运行。
公开仓库 60 天没有提交时，GitHub 会停掉定时任务，到 Actions 页重新启用即可。

装到 `~/Applications/Quiet.app`。官方版在 `/Applications/Quiet.app`，两个可以并存，名字和图标相同，用同一个文档库。只有 Apple 芯片版。

## 本机编译

```sh
./update.sh            # 有新正式版就编译安装，没有就退出
./update.sh --check    # 只看新版本和补丁能否打上
./update.sh --force    # 版本没变也重新编译
```

需要 `xcode-select --install` 和 Rust（https://rustup.rs）。
源码和编译缓存在 `~/Library/Caches/quiet-all-files`，有好几 GB，可随时删。

## 功能

- 侧栏、文件夹页、搜索都包含所有格式的文件，带类型图标和扩展名
- 点开即预览：PDF、Word、Excel、PowerPoint、iWork、图片、音视频、纯文本
- PDF、Word、PowerPoint 默认适应窗口宽度；顶栏显示「当前页 / 总页数」，可翻页、缩放（⌘+ ⌘− ⌘0 或触控板捏合）
- Excel 显示「工作表 1 / 3」，翻页即换工作表
- Word 页码：文件里有 Word 留下的分页记录时按它显示，没有时（如其他软件导出的）按版面估算；旧版 .doc 一律估算
- 只读：预览不改文件；重命名、移动、创建副本、删除作用于文件本身
- 侧栏右上角回形针按钮切换「显示所有文件 / 只显示文档」

不显示：隐藏文件、系统和 Office 临时文件、`.app` 这类包、`node_modules` 等依赖目录、`.gitignore` 忽略的文件，以及不是 Quiet 格式的 `.xml` / `.sqlite`。

## 与官方版的差别

- 应用内自动更新关闭，用 `install.sh` 或 `update.sh` 更新
- 自编译版没有官方的 Google 登录密钥，不能用 Google 登录 Quiet 云同步；登录状态与官方版分开
- 用这个版本删除的 PDF 等文件，要在这个版本的回收站里恢复

## 补丁打不上时

上游改到了同一处代码时，云端那次运行会失败，GitHub 发邮件通知，日志里列出冲突文件；已装的旧版照常可用。
把日志发给 Claude，更新 `patches/0001-all-files.patch` 后推送，会自动重新编译。

## 许可

Quiet 由 s1dashu 开发，MIT License。这里是非官方的个人修改版。
