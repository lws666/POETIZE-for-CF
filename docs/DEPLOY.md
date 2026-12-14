# 部署指南

本项目的部署分两块：**后端 API**（Worker + D1）和 **前端站点**（Worker assets + SSG 预渲染）。

两者相互独立，改动各自目录只触发对应的 CI。

---

## 〇、Fork 必改表（新人部署前逐项确认）

本仓库的 `database_id` 已改为 `<YOUR_D1_DATABASE_ID>` 占位符，CI 会从 Secret 注入；其余配置仍保留原作者（lin）自己线上在用的值。**这些非占位值不要从仓库里删掉**——它们是他生产环境正常运行的配置。你 Fork / 克隆之后，需要在**你自己的副本**里按下面 6 项改成你自己的值，原样部署会连到他的 B2、被 CORS 拦截成白屏，或因域名不属于你而部署失败。

| # | 文件 | 当前是 lin 的值 | 你在 Fork 里改成 | 不改的后果 |
|---|---|---|---|---|
| 1 | `backend/wrangler.toml` | `routes` 三条 `custom_domain`：`api.lwsnb.dpdns.org` / `api.lwsnb.eu.cc` / `img.lwsnb.eu.cc` | 删掉整个 `routes` 数组（域名去 Dashboard → Domains & Routes 手动绑定），或换成你自己的 api / img 域名 | 域名不在你的 Cloudflare 账号 → `wrangler deploy` 报错 |
| 2 | `backend/wrangler.toml` | `database_id = "<YOUR_D1_DATABASE_ID>"`（占位符） | 走 CI 自动部署：在 GitHub 配 Secret `D1_DATABASE_ID`，CI 注入占位符并 fail-closed 校验非空/格式；手动部署：本地临时替换后部署，提交前不要写回真实 ID | 未配置 Secret 时 CI 失败；Fork 必须使用自己的 Secret |
| 3 | `backend/wrangler.toml` | `ALLOWED_ORIGINS` 只放行 `www.lwsnb.eu.cc` 和几个 pages.dev | 加上你的前端域名，如 `https://你的域名` | CORS 被拒 → 前端**白屏** |
| 4 | `backend/wrangler.toml` | `B2_BUCKET = "Valaxy"`、`B2_PUBLIC_URL = "https://img.lwsnb.eu.cc"`、`B2_ENDPOINT` / `B2_REGION`（他的区域）、`MAIL_FROM = "lwsnb555555@gmail.com"`、`MAIL_FROM_NAME = "谢谢の博客"` | 换成你自己的桶名、图片域名、区域、已验证发件邮箱 | 图片 404 / 邮件从 lin 的邮箱发出 |
| 5 | `fe/src/utils/constant.js` | `baseURL: "https://api.lwsnb.eu.cc/api/legacy"` | `https://你的-worker-域名/api/legacy` | 前端请求打到 lin 的 API |
| 6 | `fe/src/utils/seo.js` | `SITE = 'https://www.lwsnb.eu.cc'` | `https://你的域名` | canonical / OG / JSON-LD 全指向 lin 的域名 |

> [!NOTE]
> 表里的「当前值」仅用于让你对照识别，描述的是仓库现状，不是让你改仓库本身。
> 请在 Fork 出来的副本里改；上游仓库的这些值需要保持原样供 lin 自己部署。

---

## 一、首次配置

### 1. Cloudflare API Token

访问 https://dash.cloudflare.com/profile/api-tokens → Create Token

需要权限：

| 范围 | 权限 |
|---|---|
| Account → Workers Scripts | Edit |
| Account → D1 | Edit |
| Zone → DNS | Edit |

> [!NOTE]
> 不再需要 `Cloudflare Pages → Edit`。前端已从 Pages 迁到 Workers，
> 走的是同一个 `Workers Scripts` 权限。

### 2. GitHub Secrets

仓库 → Settings → Secrets and variables → Actions → New repository secret

| Name | 值 | 用途 |
|---|---|---|
| `CLOUDFLARE_API_TOKEN` | 上一步的 token | 两个工作流共用 |
| `CLOUDFLARE_ACCOUNT_ID` | 账号 ID（Dashboard 右侧可见） | 两个工作流共用 |
| `D1_DATABASE_ID` | D1 数据库 ID | **后端工作流必需** |

> [!IMPORTANT]
> `D1_DATABASE_ID` 必须配置。后端工作流会用 `sed` 把它注入 `backend/wrangler.toml`
> 的 `<YOUR_D1_DATABASE_ID>` 占位符，并检查：Secret 非空、占位符已被替换、值是 UUID。
> 任一检查失败 CI 都会退出，不会部署。Fork 保护依赖仓库内保留占位符以及每个 Fork 必须自行配置 Secret。

### 3. 后端运行时密钥

不写在代码里，用 wrangler 注入到 Worker：

```bash
cd backend
npx wrangler secret put B2_ACCESS_KEY_ID
npx wrangler secret put B2_SECRET_ACCESS_KEY
npx wrangler secret put UPLOAD_TOKEN
npx wrangler secret put BREVO_API_KEY      # 注册验证码依赖它
npx wrangler secret put BOOTSTRAP_TOKEN    # 仅创建首位站长时使用，创建后建议立即删除
```

### 4. D1 数据库

```bash
cd backend

# 1. 创建库
npx wrangler d1 create blog-db
# 输出里的 database_id 填进 wrangler.toml，同时存进 GitHub Secret

# 2. 建表（新库用 schema.sql；旧库先执行增量迁移）
npx wrangler d1 execute blog-db --file=./schema.sql --remote
# 旧库（已有 users/posts 表）部署前必须执行：
npx wrangler d1 execute blog-db --file=./migrations/005_bootstrap_and_view_count.sql --remote

# 3. 验证
npx wrangler d1 execute blog-db --remote --command "SELECT name FROM sqlite_master WHERE type='table'"
```

> [!WARNING]
> `--remote` 不能省。不加这个参数只会写本地模拟库，
> 线上 D1 仍然是空的，部署后所有接口都查不到表。

---

## 二、自动部署

配置好 Secrets 后，push 到 `main` 自动触发：

| 改动路径 | 触发的工作流 | 动作 |
|---|---|---|
| `backend/**` | Deploy Backend | `npm ci` → `tsc --noEmit` → 注入 D1 ID → 部署 |
| `fe/**` | Deploy Frontend | 装 Chromium → 构建 → 预渲染 → 部署 |

两条工作流用 `paths` 隔离，互不干扰。只改 `docs/` 或 `README.md` **不会**触发任何部署。

也可以手动触发：仓库 → Actions → 选工作流 → Run workflow

### 前端工作流的完整步骤

```
1. npm ci
2. npx puppeteer browsers install chrome
3. sudo apt-get install libnss3 libatk... （15 个系统库）
4. npm install --no-save wrangler@4
5. NODE_OPTIONS=--openssl-legacy-provider npm run build
6. 冒烟检查：index.html / sort.html / about.html 是否存在
7. wrangler deploy --config wrangler.toml
```

第 3 步不能省：`ubuntu-latest` 缺 Chromium 运行所需的系统库，
不装会在预渲染时启动失败。

---

## 三、手动部署

### 后端

```bash
cd backend

export CLOUDFLARE_API_TOKEN=<token>

npm ci
npx tsc --noEmit          # 类型检查
npx wrangler deploy       # 部署
```

### 前端

```bash
cd fe

npm install

# 构建（含 sitemap 同步 + 预渲染，约 3 分钟）
NODE_OPTIONS=--openssl-legacy-provider npm run build

# 部署
npx wrangler deploy --config wrangler.toml
```

> [!IMPORTANT]
> `NODE_OPTIONS=--openssl-legacy-provider` 是必须的。
> vue-cli 用的是 webpack 4，在 Node 17+ 上会因 OpenSSL 3 报 `ERR_OSSL_EVP_UNSUPPORTED`。
> 这个变量没有写死在 `package.json` 的 build 脚本里，本地和 CI 都要手动带。

> [!NOTE]
> 前端部署目标是 **Worker**，不是 Pages。
> 不要用 `wrangler pages deploy`，那个项目现在整站 301 跳转到正式域名，
> 用来消除重复收录，重新部署会覆盖掉 `_redirects`。

---

## 四、构建流程详解

`npm run build` 实际跑三步：

```
node scripts/gen-seo.js        ① 从 API 拉最新 sitemap.xml / rss.xml
  ↓
vue-cli-service build          ② 产出 dist/（CSS、JS、静态资源）
  ↓
node scripts/prerender.js      ③ 起本地服务 → Puppeteer 逐路由预渲染
```

### ① gen-seo.js

从 `https://api.lwsnb.eu.cc/sitemap.xml` 和 `rss.xml` 拉取，
写入 `fe/public/`，覆盖旧文件。

**这一步意味着 sitemap 不需要手动更新** —— 每次构建都会自动同步。
拉取失败会保留旧文件，不阻断构建。

### ② vue-cli build

标准 Vue CLI 构建。产物在 `dist/`，带 hash 的 CSS/JS 配合 `_headers` 做长缓存。

### ③ prerender.js

起一个本地 HTTP 服务（端口 4399），用 Puppeteer 逐个访问路由，
等页面渲染完成后把 DOM 序列化成静态 HTML。

关键等待条件：

| 页面类型 | 等待条件 |
|---|---|
| 文章页 | `.article-title` 出现 + 正文 > 500 字 + 所有 `el-image` 就绪 |
| 首页 | `.recent-post-item` 出现 + 所有 `el-image` 就绪 |
| 其他页 | 正文 > 150 字 + 所有 `el-image` 就绪 |

`el-image` 就绪的判定：不再有 `.el-image__placeholder`，且 `<img>` 的
`complete` 为 true、`naturalWidth > 0`。这一步不能省 —— Element 的
`el-image` 先渲染占位符，等图片解码完才插入真实 `<img>`，
过早落盘会导致静态 HTML 里封面是空的。

等待上限 30 秒（60 轮 × 500ms）。

产出的是**扁平 `.html` 文件**（`article/71.html`，不是 `article/71/index.html`），
这样 Workers assets 能按路径直接命中，无需通配重写。

---

## 五、SEO 文件

### sitemap.xml / rss.xml

由 `gen-seo.js` 在构建时自动从 API 同步，**不需要手动维护**。

需要手动检查时：

```bash
curl -s https://api.lwsnb.eu.cc/sitemap.xml | head -20
```

### robots.txt

在 `fe/public/robots.txt`，静态文件，需要手动改。

注意：Cloudflare 的 AI Crawl Control 会在边缘自动注入一份托管规则块。
**不要把这个块手工粘进 `robots.txt`**，否则输出里会出现两份重复规则。

### 关于 Pages Functions 的历史坑

早期尝试过用 `_worker.js` 做代理来动态生成 sitemap，
结果整站 `Error 1019 Compute server error`，已放弃。
现在的方案是构建时同步静态文件，简单可靠。

---

## 六、回滚

### 后端

```bash
cd backend
npx wrangler deployments list        # 看历史版本
npx wrangler rollback <version-id>   # 注意是 version-id，不是 deployment-id
```

### 前端

同样用 wrangler：

```bash
cd fe
npx wrangler deployments list
npx wrangler rollback <version-id>
```

也可以在 Cloudflare Dashboard → Workers & Pages → lwsnb-ssg → Deployments
里选历史版本回滚。

> [!NOTE]
> 前端回滚只回滚静态产物。如果问题出在数据（比如某篇文章内容错了），
> 回滚 Worker 没用，需要改数据库后重新构建。

---

## 七、域名绑定

### 前端域名（www）

`fe/wrangler.toml` 里**故意不写 `routes`**。

原因：`www.lwsnb.eu.cc` 的 DNS 走的是 `saas.sin.fan` 的 CDN 链路（手工 CNAME），
域名到 Worker 的绑定已在 Cloudflare 侧持久保存。

如果写 `custom_domain`，wrangler 每次部署都会尝试重建绑定，报：

```
Hostname 'www.lwsnb.eu.cc' already has externally managed DNS records [code: 100117]
```

这是**假失败** —— 代码其实已经上传成功，只是最后一步报错让 CI 变红。

需要改绑定时，去 Dashboard → Workers & Pages → lwsnb-ssg → Settings → Domains
手动操作，或单独用 wrangler 命令处理，不要写回 `wrangler.toml`。

### 后端域名（api / img）

`backend/wrangler.toml` 里正常配置了三条 `custom_domain`：

```toml
routes = [
  { pattern = "api.lwsnb.dpdns.org", custom_domain = true },
  { pattern = "api.lwsnb.eu.cc",     custom_domain = true },
  { pattern = "img.lwsnb.eu.cc",     custom_domain = true },
]
```

这三条 DNS 是标准 Workers 托管记录，重新绑定不会报 100117，
所以后端工作流可以正常带 `routes` 部署（历史 CI 均成功）。

只有前端的 `www` 走 CDN 中转链路，才会踩到那个问题 —— 两者情况不同。

---

## 八、常见问题

### 构建报 `ERR_OSSL_EVP_UNSUPPORTED`

缺环境变量：

```bash
NODE_OPTIONS=--openssl-legacy-provider npm run build
```

### 预渲染报 `Target closed` / `Navigation timeout`

Chromium 启动失败，通常是缺系统库或内存不足。

Linux 上需要装：

```bash
sudo apt-get install -y \
  libnss3 libatk1.0-0 libatk-bridge2.0-0 libcups2 libdrm2 \
  libxkbcommon0 libxcomposite1 libxdamage1 libxfixes3 libxrandr2 \
  libgbm1 libasound2t64 libpango-1.0-0 libcairo2 libxss1
```

CI 里已包含这一步。本地如果跑不动，也可以只部署后端 + 用 CI 构建前端。

### 预渲染成功但封面是空白

`el-image` 的占位符没被替换。检查 `prerender.js` 里的 `imageReady` 判断是否还在。

远程封面（走 `api.lwsnb.eu.cc`）比本地相对路径慢，等待时间不够就会踩到。

### 部署报 `code 100117`

见上面「七、域名绑定」。属于假失败，代码已上传。

### 部署报 `code 100324`（Infinite loop detected）

`public/_redirects` 里用了 Pages 的 200 重写语法，Workers assets 不支持。

```
/admin/*  /index.html  200    ← 这行会报错
```

删掉该文件，用 `wrangler.toml` 的 `not_found_handling` 做兜底。

### 部署后页面 522

DNS 记录指向了 zone 通用 IP。自定义域名应让 Workers 自己管理绑定，
或检查面板里 CNAME 是否指向正确的 Worker 路由。

### 后端部署后接口全报「no such table」

D1 建表时漏了 `--remote`。重新执行：

```bash
cd backend
npx wrangler d1 execute blog-db --file=./schema.sql --remote
```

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
# 方式一：手动触发 CI（推荐，不用改代码）
#   GitHub → Actions → Deploy Frontend → Run workflow

# 方式二：本地构建后部署
cd fe && NODE_OPTIONS=--openssl-legacy-provider npm run build && npx wrangler deploy
```

> [!NOTE]
> 空提交（`git commit --allow-empty`）**不会**触发前端部署 ——
> 工作流配了 `paths: ['fe/**']`，没改 `fe/` 下的文件就不触发。
> 要用手动触发或改一下 `fe/` 里的文件。

### 上传图片返回「CSRF 校验失败」

`/api/upload` 走 Cookie 鉴权时会校验 CSRF 双提交。脚本调用有两种解法：

1. 用 `blg_` 前缀的 API token 放 `Authorization` 头（豁免 CSRF）
2. 同时把同一个 token 放进 `Cookie: csrf=xxx` 和 `X-CSRF-Token: xxx`

登录返回的 `sess_` 只能走第 2 种，且不能放 `Authorization` 头
（那个位置只认 `blg_` token）。

---

## 九、创建站长账号（受控 bootstrap）

公开注册接口已不再让首个注册者自动成为站长。正确流程：

1. 在 Worker secrets 中配置一次性 `BOOTSTRAP_TOKEN`。
2. 前台正常注册账号（必须填写邮箱验证码）。
3. 注册请求额外带上 `bootstrapToken` 字段（官方前端不暴露该字段，用脚本/API 调用）：

```bash
curl -X POST 'https://你的API域名/api/legacy/user/regist' \
  -H 'Content-Type: application/json' \
  -d '{"username":"owner","password":"你的强密码","email":"you@example.com","code":"邮箱收到的验证码","bootstrapToken":"你配置的 BOOTSTRAP_TOKEN"}'
```

4. 仅当库中尚无站长且 token 正确时，该账号会成为 `user_type=0 / role=admin`；
   并发情况下由 `INSERT ... WHERE NOT EXISTS` 与部分唯一索引保证最多一个站长。
5. 创建成功后立即删除 `BOOTSTRAP_TOKEN` secret：

```bash
cd backend
npx wrangler secret delete BOOTSTRAP_TOKEN
```

> [!IMPORTANT]
> 旧库若已有站长，不要执行 bootstrap；公开注册一律是普通用户。
> `role` 与 `user_type` 现在一一对应：`0=admin(站长)`、`1=write(管理员)`、`2=read(普通用户)`。
> 旧库里若存在 `user_type=1, role=admin` 的残留数据，登录鉴权会按 `user_type` 推导为 write，
> 需要站长在后台重新保存一次用户类型以同步字段。

