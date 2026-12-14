# POETIZE for CF

[![GitHub stars](https://img.shields.io/github/stars/lws666/POETIZE-for-CF?style=social)](https://github.com/lws666/POETIZE-for-CF/stargazers)
[![Frontend](https://img.shields.io/badge/Frontend-Vue%202.6-42b883?logo=vue.js)]()
[![Backend](https://img.shields.io/badge/Backend-Cloudflare%20Workers-f38020?logo=cloudflare)]()
[![Database](https://img.shields.io/badge/Database-D1-f38020?logo=cloudflare)]()
[![Rendering](https://img.shields.io/badge/Rendering-SSG%20%E9%A2%84%E6%B8%B2%E6%9F%93-00b4d8)]()
[![License](https://img.shields.io/badge/License-AGPL%20v3-blue)](https://www.gnu.org/licenses/agpl-3.0.html)
[![Last Commit](https://img.shields.io/github/last-commit/lws666/POETIZE-for-CF?label=Last%20Commit)](https://github.com/lws666/POETIZE-for-CF/commits)
[![Repo Size](https://img.shields.io/github/repo-size/lws666/POETIZE-for-CF?label=Repo%20Size)](https://github.com/lws666/POETIZE-for-CF)

> ⭐ **如果这个项目对你有帮助，点个 Star 支持一下～**
>
> 📖 **完整文档：https://docs.lwsnb.eu.cc** — 部署指南、接口文档、安全说明、快速开始

基于开源项目 [POETIZE](https://poetize.cn) 二次开发的**动态博客系统**。前端保留官方 Vue 2.6 原版，后端用 **Cloudflare Workers + D1** 完全重写，替换掉原本需要独立服务器的 Java SpringBoot + MySQL。

发布文章**无需重新构建**，数据落 D1 即时生效。同时用 **SSG 预渲染**输出静态 HTML，兼顾 SEO 与首屏速度。

> [!IMPORTANT]
> **为什么重写后端**
> 官方后端是 Java SpringBoot，部署需要一台服务器 + MySQL。
> 本项目的后端跑在 Cloudflare 边缘网络，**零服务器成本**，
> 通过一层适配器把 D1 数据映射成官方接口格式，**前端一行代码不改**。

> [!NOTE]
> **为什么还要预渲染**
> 纯 CSR 的 SPA 对搜索引擎不友好：百度这类不执行 JS 的爬虫只能看到空壳，
> 文章页的 canonical 还会全部指向首页，被判重复内容。
> 现在构建时用 Puppeteer 把每个路由跑一遍，产出静态 HTML，
> 爬虫无需执行 JS 即可读到正文、标题、结构化数据。

---

### 📍 快速导航

- 📖 [完整文档站](https://docs.lwsnb.eu.cc)
- 🚀 [在线演示](#-在线演示)
- ✨ [功能特性](#-功能特性)
- 🏗️ [架构说明](#%EF%B8%8F-架构说明)
- 🔍 [SEO 方案](#-seo-方案)
- 📦 [目录结构](#-目录结构)
- 🖥️ [环境要求](#%EF%B8%8F-环境要求)
- 🚀 [部署步骤](#-部署步骤)
- ⚙️ [配置说明](#%EF%B8%8F-配置说明)
- 🔌 [接口文档](#-接口文档)
- 🔒 [安全说明](#-安全说明)
- ❓ [常见问题](#-常见问题)

---

## 🚀 在线演示

| 服务 | 地址 |
|---|---|
| 博客前端 | https://www.lwsnb.eu.cc |
| 文档站 | [docs.lwsnb.eu.cc](https://docs.lwsnb.eu.cc) |
| 后端 API | https://api.lwsnb.eu.cc |
| 代码仓库 | https://github.com/lws666/POETIZE-for-CF |

---

## ✨ 功能特性

| 模块 | 说明 |
|---|---|
| **文章管理** | 发布、编辑、删除、分类、标签、封面、置顶 |
| **访问控制** | 公开 / 登录可见 / 等级可见（LV1-LV6）/ 密码访问 |
| **用户系统** | 注册、登录、等级、用户类型（站长/管理员/普通） |
| **邮箱验证** | 注册验证码，Brevo 发信，15 分钟有效 |
| **评论系统** | 多级回复、点赞、表情、图片 |
| **内容模块** | 随笔、树洞、留言板、表白墙、收藏夹、友人帐 |
| **资源管理** | B2 直传、图库复用、缩略图预览 |
| **管理后台** | 13 个管理页：文章、编辑、分类、评论、用户、资源、资源配置、配置项、友链、树洞、表白墙、站点设置、仪表盘 |
| **SSG 预渲染** | 16 个路由静态直出，爬虫无需执行 JS |
| **SEO** | sitemap、robots、RSS、OG 卡片、JSON-LD、面包屑 |
| **CDN 缓存** | 分级缓存策略，图片边缘命中 |

---

## 🏗️ 架构说明

```
┌─────────────┐
│   浏览器     │
└──────┬──────┘
       │
       │  HTTPS
┌──────▼──────────────────────────────────┐
│  Cloudflare Workers · lwsnb-ssg          │
│  静态资源（assets 模式）                  │
│  ├─ dist/*.html      预渲染好的页面       │
│  ├─ dist/css|js      带 hash 的产物       │
│  └─ not_found_handling: SPA 兜底          │
└─────────────────────────────────────────┘
       │  fetch /api/*
┌──────▼──────────────────────────────────┐
│  Cloudflare Workers · blog-worker        │
│  （后端 API）                             │
└──────┬──────────────┬───────────────────┘
       │              │
  ┌────▼────┐   ┌─────▼──────┐   ┌─────────┐
  │   D1    │   │     B2     │   │  Brevo  │
  │ （数据） │   │  （存储）   │   │ （邮件） │
  └─────────┘   └────────────┘   └─────────┘
```

**关键设计：接口分两层**

| 层 | 路径 | 用途 |
|---|---|---|
| 自有 API | `/api/*` | 本项目设计，`{success, data}` 信封 |
| 官方适配层 | `/api/legacy/*` | 模拟原 Java 后端，`{code, message, data}` |

适配层的存在，让官方 Vue 前端**无需任何改动**即可运行，只需把 `baseURL` 指过来。

**构建流程**

```
npm run build
  ├─ 1. gen-seo.js      从 API 拉取最新 sitemap.xml / rss.xml
  ├─ 2. vue-cli build   产出 dist/（CSS、JS、静态资源）
  └─ 3. prerender.js    起本地服务 → Puppeteer 逐路由截图 → 写静态 HTML
```

预渲染产出的是**扁平 `.html` 文件**（如 `article/71.html`，不是 `article/71/index.html`），
这样 Workers assets 能按路径直接命中，无需通配重写。

---

## 🔍 SEO 方案

前端是 CSR，但通过预渲染 + 动态 head 管理，做到了静态站级别的可索引性。

### 预渲染

构建时把 16 个路由各跑一遍，产出完整 HTML：

| 类型 | 路由 |
|---|---|
| 固定页 | `/` `/sort` `/weiYan` `/jotting` `/favorite` `/love` `/message` `/about` `/friend` `/travel` |
| 文章页 | `/article/{id}`（按 API 返回的动态生成） |

爬虫拿到的 HTML 里，正文、标题、描述、结构化数据都是现成的。

### 结构化数据（JSON-LD）

| 类型 | 用在哪 | 作用 |
|---|---|---|
| `WebSite` | 所有页 | 站点名、语言、发布方归属 |
| `Organization` | 所有页 | 站名 + logo |
| `BreadcrumbList` | 所有页 | 搜索结果里的路径层级 |
| `BlogPosting` | 文章页 | 文章富媒体卡（标题/日期/作者/封面/分区/关键词/字数） |
| `ProfilePage` | `/about` | 作者档案 |
| `CollectionPage` | `/sort` | 索引页标注 |

文章页面包屑是 5 级真实路径：

```
首页 > 文章 > 技术 > Cloudflare > 文章标题
 ↓      ↓      ↓        ↓
 /    /sort  ?sortId=x  ?labelId=y
```

### 踩过的坑

| 问题 | 成因 | 解法 |
|---|---|---|
| canonical 指向 `127.0.0.1:4399` | 预渲染跑在本地服务，代码用 `location.origin` 拼接 | 只取 pathname，主机名固定用正式域名 |
| Bing 判「标题过短」 | 路由守卫把文章页标题先重置成站点名（5 字），Bing 在中间态取快照 | 文章路由跳过标题重置，保留预渲染值 |
| 图片缺 `alt` | `el-image` 渲染的 `<img>` 不带 alt | 三层兜底：全局补 + 组件补 + 序列化前统一补 |
| 重复网页 | Pages 旧站、workers.dev、http 三份同内容 | Pages 301、关 workers.dev、强制 HTTPS |

---

## 📦 目录结构

```
POETIZE-for-CF/
├── fe/                         前端（官方 poetize-ui 改造）
│   ├── src/
│   │   ├── components/         页面组件
│   │   │   ├── common/         通用组件（含 pingMonitor、printer 等）
│   │   │   └── admin/          后台管理页
│   │   ├── utils/
│   │   │   ├── constant.js     baseURL 等配置
│   │   │   ├── request.js      请求封装
│   │   │   └── seo.js          canonical / OG / JSON-LD / h1 / alt
│   │   ├── store/              Vuex
│   │   └── assets/css/         全局样式
│   ├── public/                 静态资源、index.html、_headers
│   ├── scripts/
│   │   ├── gen-seo.js          构建前同步 sitemap / rss
│   │   └── prerender.js        Puppeteer 预渲染
│   ├── wrangler.toml           Worker 部署配置
│   └── vue.config.js
│
├── backend/                    后端（Cloudflare Worker）
│   ├── src/
│   │   ├── index.ts            入口、CORS、安全头
│   │   ├── lib/                类型、鉴权、加密、B2、邮件
│   │   ├── routes/             自有 API
│   │   └── legacy/             官方接口适配层
│   ├── schema.sql              数据库结构（17 张表）
│   └── wrangler.toml
│
├── docs/                       文档源文件（唯一来源）
│   ├── API.md                  接口文档
│   ├── DEPLOY.md               部署指南
│   ├── SECURITY.md             安全审查记录
│   ├── MAIL.md                 邮件服务配置
│   └── ASSETS.md               图片资源优化
│
├── docs-site/                  文档站（VitePress）
│   ├── .vitepress/config.mjs   站点配置、导航、搜索
│   ├── scripts/sync-docs.mjs   从 docs/ 同步页面
│   ├── guide/                  指南页（构建时生成）
│   └── reference/              参考页（构建时生成）
│
└── .github/workflows/          CI/CD
    ├── deploy-backend.yml      改动 backend/** 时触发
    ├── deploy-frontend.yml     改动 fe/** 时触发
    └── deploy-docs.yml         改动 docs-site/** 或 docs/*.md 时触发
```

---

## 🖥️ 环境要求

| 工具 | 版本 | 说明 |
|---|---|---|
| Node.js | ≥ 20 | CI 用 22；预渲染依赖 Puppeteer |
| npm | ≥ 10 | 随 Node 安装 |
| Cloudflare 账号 | - | 免费版即可 |
| Git | ≥ 2.30 | - |

> [!NOTE]
> 前端用的是 **vue-cli 4 + webpack 4**，在 Node 17+ 上构建必须加
> `NODE_OPTIONS=--openssl-legacy-provider`，否则报 `ERR_OSSL_EVP_UNSUPPORTED`。
> 这个变量在 `package.json` 的 build 脚本里没有写死，CI 和本地都要手动带。

预渲染需要 Chromium。CI 里显式安装，本机首次运行会自动下载（约 130MB）。

---

## 🚀 部署步骤

### 通用前置

```bash
git clone https://github.com/lws666/POETIZE-for-CF.git
cd POETIZE-for-CF
```

### 🔐 获取必要令牌

**1. Cloudflare API Token**

访问 https://dash.cloudflare.com/profile/api-tokens → Create Token

需要权限：

| 范围 | 权限 |
|---|---|
| Account → Workers Scripts | Edit |
| Account → D1 | Edit |
| Account → Workers KV | Edit |
| Zone → DNS | Edit |

**2. Brevo API Key**（邮箱验证，可选）

https://www.brevo.com 注册 → Settings → SMTP & API → API Keys

---

### 后端部署

```bash
cd backend

# 1. 创建 D1 数据库
npx wrangler d1 create blog-db
# 把输出里的 database_id 填进 wrangler.toml

# 2. 初始化表结构（新库 schema.sql；旧库必须先执行增量迁移）
npx wrangler d1 execute blog-db --file=./schema.sql --remote
# 旧库：
npx wrangler d1 execute blog-db --file=./migrations/005_bootstrap_and_view_count.sql --remote

# 3. 配置密钥
npx wrangler secret put B2_ACCESS_KEY_ID
npx wrangler secret put B2_SECRET_ACCESS_KEY
npx wrangler secret put UPLOAD_TOKEN
npx wrangler secret put BREVO_API_KEY     # 注册验证码依赖它
npx wrangler secret put BOOTSTRAP_TOKEN   # 仅创建首位站长时使用，创建后删除

# 4. 部署
npx wrangler deploy
```

---

### 前端部署

```bash
cd fe

# 1. 修改接口地址
vi src/utils/constant.js
# baseURL 改成你的 Worker 域名

# 2. 修改预渲染与 SEO 里的域名
vi scripts/prerender.js    # STATIC_ROUTES 数组（约第 38 行），增删固定页
vi src/utils/seo.js        # 第 34 行 const SITE = 'https://你的域名'

# 3. 安装依赖
npm install

# 4. 构建（含 sitemap 同步 + 预渲染，约 3 分钟）
NODE_OPTIONS=--openssl-legacy-provider npm run build

# 5. 部署到 Worker
npx wrangler deploy --config wrangler.toml
```

> [!IMPORTANT]
> `src/utils/seo.js` 顶部的 `SITE` 常量必须改成你的正式域名。
> 它是 canonical、OG、JSON-LD 里所有绝对地址的来源。
> 改错了会导致搜索引擎读到错误的规范网址，文章被判重复内容。

---

### 自动部署（推荐）

配置 GitHub Secrets 后，push 到 `main` 自动构建部署：

```
仓库 → Settings → Secrets and variables → Actions

CLOUDFLARE_API_TOKEN
CLOUDFLARE_ACCOUNT_ID
```

| 改动路径 | 触发的工作流 | 动作 |
|---|---|---|
| `backend/**` | `deploy-backend.yml` | 类型检查 → 部署 Worker |
| `fe/**` | `deploy-frontend.yml` | 装 Chromium → 构建 → 预渲染 → 部署 Worker |
| `docs-site/**` / `docs/*.md` | `deploy-docs.yml` | 同步文档 → VitePress 构建 → 部署 Worker |

两条工作流用 `paths` 隔离，互不干扰。

---

## ⚙️ 配置说明

### 站点配置（D1 `site_config` 表，21 项）

| 键 | 说明 | 示例 |
|---|---|---|
| `webName` | 站点名称 | 洛神的博客 |
| `webTitle` | 站点标题 | 洛神的博客 |
| `author` | 站长昵称 | 洛神 |
| `avatar` | 头像地址 | /avatar.jpg |
| `backgroundImage` | 背景图 | /hero.webp |
| `randomCover` | 随机封面池（JSON 数组）| `["/covers/1.webp"]` |
| `notices` | 公告（JSON 数组）| `["欢迎"]` |
| `footer` | 页脚文案 | © 2026 |
| `bar.menu.show` | 导航菜单（逗号分隔）| 首页,记录,家 |
| `push.enable` | 首页弹窗开关 | `true` / `false` |
| `siteOrigin` | 图片绝对化源 | https://www.xxx.cc |
| `webStaticResourcePrefix` | 静态资源前缀 | `/` |

后台改法：**配置管理 → 编辑**，全中文名，图形化操作。

### 环境变量（`backend/wrangler.toml` 的 `[vars]`）

```toml
ALLOWED_ORIGINS = "https://www.lwsnb.eu.cc"   # CORS 白名单，逗号分隔
B2_ENDPOINT = "https://s3.us-east-005.backblazeb2.com"
B2_REGION = "us-east-005"
B2_BUCKET = "Valaxy"
B2_PUBLIC_URL = "https://img.lwsnb.eu.cc"
MAIL_FROM = "admin@example.com"
MAIL_FROM_NAME = "洛神的博客"
SESSION_TTL_HOURS = "168"
```

### 前端 Worker（`fe/wrangler.toml`）

```toml
name = "lwsnb-ssg"
compatibility_date = "2026-09-01"

# 故意不写 routes：域名绑定已在面板持久保存，
# 写 custom_domain 会让每次部署都尝试重建，报 code 100117 假失败。
workers_dev = false      # 关掉 workers.dev，避免重复入口
preview_urls = false

[assets]
directory = "./dist"
not_found_handling = "single-page-application"
```

### 缓存与安全头（`fe/public/_headers`）

| 路径 | 策略 |
|---|---|
| `/css/*` `/js/*` | 1 年 immutable（文件名带 hash） |
| `/covers/*` | 30 天 |
| `/assets/*` | 1 天 + must-revalidate |
| `/` `/index.html` | 不缓存 |
| 全部 | `X-Content-Type-Options` / `X-Frame-Options` / `Referrer-Policy` / `Permissions-Policy` |

---

## 🔌 接口文档

完整文档见 **[docs/API.md](docs/API.md)**，这里列几个关键约定。

### 响应信封

```json
// 自有 API
{ "success": true, "data": {...} }

// 官方适配层
{ "code": 200, "message": "success", "data": {...} }
```

### 三种凭证传法

| 方式 | 传法 | 场景 |
|---|---|---|
| 标准 | `Authorization: Bearer sess_xxx` | 脚本、自有 API |
| **裸 token** | `Authorization: sess_xxx` | **官方前端就是这样** |
| Cookie | `Cookie: sid=sess_xxx` | 同域 |

> [!WARNING]
> 裸 token 支持是必须的。官方 `request.js` 写的是
> `headers = { "Authorization": localStorage.getItem("userToken") }`，
> **没有 `Bearer ` 前缀**。缺这个兼容会导致「登录了还是未登录」。

### 字段类型约定（血泪教训）

| 字段 | 必须 | 违反后果 |
|---|---|---|
| `notices` `randomCover` | **JSON 字符串** | `Unexpected token '欢'` |
| `sort` `label` | **对象** | 显示 `undefined` |
| `defaultStoreType` | **必须有值** | 显示 `undefined` |
| `listTreeHole` | **数组** | 弹幕空白 |
| `listCollect` | **分组对象** | 收藏夹空白 |

### HTTP 方法对照

多个删除接口前端用 **GET**，不是 POST：

```
article/deleteArticle         GET
sysConfig/deleteConfig        GET
family/deleteFamily           GET
webInfo/deleteTreeHole        GET
webInfo/deleteResourcePath    GET
resource/deleteResource       POST   ← 只有这个是 POST
```

---

## 🔒 安全说明

详见 **[docs/SECURITY.md](docs/SECURITY.md)**。

**已实施**

| 项 | 措施 |
|---|---|
| 密码存储 | PBKDF2-SHA256，10 万次迭代 |
| 令牌存储 | 只存 SHA-256 哈希，库中无明文 |
| 恒定时间比较 | 密码校验、静态令牌比对 |
| SQL 注入 | 全部 `bind` 参数化，列名是常量 |
| XSS | 用户输入统一 HTML 转义 |
| 路径穿越 | `includes('..')` 拦截 |
| SVG 上传 | 扫描 `<script>` / `onerror` |
| CORS | 白名单 + credentials 条件放行 |
| 禁用用户 | 会话查询强制校验 `disabled` |
| CSRF | 双提交 Cookie 校验 |

**已知限制**

- 登录限流是内存 Map，Worker 多实例下不共享
- 无操作审计日志
- 注册密码仅要求 6 位

---

## ❓ 常见问题

### 构建报 `ERR_OSSL_EVP_UNSUPPORTED`

缺环境变量：

```bash
NODE_OPTIONS=--openssl-legacy-provider npm run build
```

### 预渲染报 `Target closed` 或 `Navigation timeout`

本机内存不足或 Chromium 缺系统库。Linux 上需要：

```bash
sudo apt-get install -y libnss3 libatk1.0-0 libatk-bridge2.0-0 \
  libcups2 libdrm2 libxkbcommon0 libxcomposite1 libxdamage1 \
  libxfixes3 libxrandr2 libgbm1 libasound2t64 libpango-1.0-0 \
  libcairo2 libxss1
```

CI 里已包含这一步。

### 部署报 `code 100117`（域名已有外部 DNS 记录）

`fe/wrangler.toml` 里写了 `custom_domain`，而该域名已有手工 CNAME
（比如走 CDN 中转）。**代码其实已上传成功**，只是绑定这一步报错。

解法：从 `wrangler.toml` 移除 `routes`。域名绑定会持久保存，
不需要每次部署重建。

### 部署报 `code 100324`（Infinite loop detected）

`public/_redirects` 里用了 Pages 的 200 重写语法，Workers assets 不支持。
删掉该文件，用 `wrangler.toml` 的 `not_found_handling` 做兜底。

### 部署后页面 522

DNS 记录指向了 zone 通用 IP。自定义域名应让 Workers 自己管理，
或在面板里把 CNAME 指向正确的 Worker 路由。

### 接口返回 200 但前端显示未登录

官方 `request.js` 传的是裸 token（无 `Bearer ` 前缀），后端必须兼容。

### 后台资源列表图片「加载失败」

`secureHeaders` 注入了 `Cross-Origin-Resource-Policy: same-origin`，
`/api/album/file/*` 需要跳过该中间件并返回 `Access-Control-Allow-Origin: *`。

### 改了配置前台不生效

后台保存后必须 commit 回 Vuex store（`loadWebInfo`），
只调 `getWebInfo()` 刷新表单是不够的。

### 改了文章但线上还是旧的

页面是预渲染的，改数据后需要重新构建才能反映到静态 HTML。

```bash
# 方式一：推一次空提交触发 CI
git commit --allow-empty -m "chore: 重建" && git push

# 方式二：本地构建后部署
cd fe && NODE_OPTIONS=--openssl-legacy-provider npm run build && npx wrangler deploy
```

### 验证码邮件收不到

优先看 Brevo 后台的投递日志。常见原因：

- `eu.cc` 这类免费公共域被 Gmail 判定为垃圾邮件
- 发件人未在 Brevo 验证

### 发布文章后首页看不到

检查文章的 `categories` 是否为空。前端首页只渲染 `getSortInfo`
返回的分类，未分类文章会落到 `sortId=0`，不在列表中。

---

## 📄 License

本项目基于 [POETIZE](https://poetize.cn) 二次开发，遵循其原始许可证：

**[GNU AGPL-3.0](https://www.gnu.org/licenses/agpl-3.0.html)**

> [!WARNING]
> AGPL-3.0 是**强 copyleft** 许可证。如果你修改本项目并通过网络提供服务
> （包括部署成网站），必须以相同许可证公开修改后的完整源代码。
>
> 这是官方 POETIZE 的要求，不是本项目额外附加的。

## 🙏 致谢

- 前端来自开源项目 [POETIZE](https://poetize.cn)，感谢原作者 sara
- 图标与部分静态资源来自官方仓库
- 连通性监测图由 [vps789.com](https://vps789.com) 提供
