-- 005: 受控 bootstrap、单站长约束与文章热度
--
-- 部署前必须先在目标 D1 手动应用本迁移（本地或隔离环境验证可用 wrangler d1 execute --local）。
-- 严禁在未经确认的生产库直接执行。旧库若已存在多个 user_type=0 站长，
-- 必须先人工确认并保留唯一站长，否则创建唯一索引会失败。

ALTER TABLE posts ADD COLUMN view_count INTEGER NOT NULL DEFAULT 0;
CREATE INDEX IF NOT EXISTS idx_posts_view_count ON posts(view_count DESC);

CREATE UNIQUE INDEX IF NOT EXISTS idx_users_single_boss ON users(user_type) WHERE user_type = 0;
