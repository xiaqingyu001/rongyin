# 绒音官方网站（预览）

独立静态官网源代码，位于 `website/`，与 Flutter 主应用 `app/` 分离。

## 本地预览

直接用任意静态 HTTP 服务打开此目录，例如：

```bash
python3 -m http.server 8080 --directory website
```

访问 `http://localhost:8080`。

## GitHub Pages 预览路径

此网站由主仓库 Pages 工作流复制到 Flutter Web 构建产物的 `/official/` 子目录，因此不会覆盖现有绒音 Flutter Web 首页。

预览地址：`https://xiaqingyu001.github.io/rongyin/official/`

## 自定义域名（以后再配置）

域名注册并完成 DNS 配置后，再考虑绑定 `www.rongyinfurry.cn`。不要在域名尚未注册时添加 CNAME 或 GitHub Pages custom domain 设置。

## 内容状态

- 官网是介绍与导航页面，不提供尚未发布的 APK 下载。
- 版本、隐私政策、用户协议等正式信息须在确认后补充。
- 网站当前使用 GitHub Pages 预览地址；域名绑定尚未完成。
