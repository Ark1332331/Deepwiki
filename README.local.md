# DeepWiki Open — 本地自用部署说明（Windows + Docker）

本文档仅包含两部分：
1) 本次代码修改内容与新增/修改的功能；2) 本地部署自用步骤。

生成侧按 DeepSeek（OpenAI-compatible），向量化/embedding 按 SiliconFlow（OpenAI-compatible embeddings）。

---

## 1. 本次改动点（文件 + 新增/修改功能）

> 下面只列“与本次自用部署相关”的改动。

### A) Provider / 配置能力增强
- `api/config/generator.json`
  - 新增 provider：`deepseek`（OpenAIClient + `initialize_kwargs`：`api_key`/`base_url`）。
- `api/config.py`
  - `get_model_config()` 透传 `initialize_kwargs`（让 OpenAI-compatible provider 能指定 base_url/key）。
  - 新增 `DEEPWIKI_EMBEDDER_TYPE=siliconcloud` 的配置分支。
- `api/rag.py`
  - 构造 `adal.Generator(...)` 时支持 `initialize_kwargs` 实例化 `model_client`。

### B) SiliconFlow embeddings（OpenAI-compatible embeddings）
- `api/config/embedder.json`
  - 新增 `embedder_siliconcloud`：OpenAIClient + `${OPENAI_API_KEY}`/`${OPENAI_BASE_URL}` + `encoding_format: "float"`。
- `api/tools/embedder.py`
  - 支持 `embedder_type == "siliconcloud"` 的选择逻辑。

### C) WebSocket 结构生成链路修复（关键）
- `api/websocket_wiki.py`
  - `provider in {"openai", "deepseek"}` 作为 OpenAI-compatible providers，支持 DeepSeek 流式 chunk 的 `choices[0].delta.content` 解析。
  - **结构请求检测**：发现用户 query 包含 `<wiki_structure` 时，跳过 `prepare_retriever()`。
  - **提前 close**：结构请求中，stream 内检测到 `</wiki_structure>` 立即 close WebSocket，避免前端一直等。
  - retriever/embedding 准备失败改为 **降级继续生成**（不再直接 close 并返回错误）。

### D) HTTP fallback 链路对齐
- `api/simple_chat.py`
  - 与 WebSocket 对齐：`provider in {"openai", "deepseek"}` 走 OpenAI-compatible。
  - retriever/embedding 失败改为 **降级继续生成**。

### E) 前端稳定性与 XML 提取增强
- `src/app/[owner]/[repo]/page.tsx`
  - 修复 ws/wss URL 构造（`http:`→`ws:`，`https:`→`wss:`）。
  - 清理重复 `onopen` 赋值，连接超时逻辑更稳定。
  - XML 提取更宽松：HTML unescape + 正则支持 `<wiki_structure ...>` + `i/m`。

### F) Docker / Compose 运行体验
- `docker-compose.yml`
  - 宿主 Web 端口改为可配置：`${WEB_PORT:-3000}:3000`。
  - `.adalflow` 挂载改为仓库内路径：`./.adalflow:/root/.adalflow`。
- `docker-compose.ghcr.yml`（新增）
  - 直接使用 GHCR 镜像；挂载 `./api`（热更新后端修复）；挂载 `./docker/start.safe.sh` 作为容器启动脚本。
- `docker/start.safe.sh`（新增）
  - 更稳妥地加载 `.env`（避免 `export` 空参数打印全部环境变量）。
- `Dockerfile` / `Dockerfile-ollama-local`
  - provider key 检查改为“宽松提示”，不再强依赖 OpenAI/Google。

---

## 2. 本地部署（自用教程）

### 3.1 前置条件
- Windows 10/11
- Docker Desktop（已启用 Compose v2）

### 3.2 准备 `.env`
在仓库根目录创建 `.env`（注意：仓库默认忽略 `.env*`，属于自用配置）。

最小可用示例（按你的 key 替换）：

```bash
# API 端口（后端 FastAPI）
PORT=8001

# Web 端口（前端 Next.js 对外暴露端口；避免 3000 冲突）
WEB_PORT=3001

# 生成：DeepSeek（OpenAI-compatible）
DEEPSEEK_API_KEY=YOUR_DEEPSEEK_KEY
DEEPSEEK_API_BASE=https://api.deepseek.com/v1

# 向量化：SiliconFlow（OpenAI-compatible embeddings）
DEEPWIKI_EMBEDDER_TYPE=siliconcloud
OPENAI_API_KEY=YOUR_SILICONFLOW_KEY
OPENAI_BASE_URL=https://api.siliconflow.cn/v1
SILICONCLOUD_EMBEDDING_MODEL=BAAI/bge-m3

# 日志
LOG_LEVEL=INFO
```

说明：这里用 `${OPENAI_API_KEY}`/`${OPENAI_BASE_URL}` 指向 SiliconFlow，是因为 embedder 走 OpenAI-compatible embeddings 协议；它不等于“必须用 OpenAI”。

### 3.3 启动（推荐 GHCR 版本）
```bash
docker compose -f docker-compose.ghcr.yml up -d --pull always
```

打开页面：
- `http://localhost:3001`

健康检查（可选）：
- `http://localhost:8001/health`

查看日志：
```bash
docker compose -f docker-compose.ghcr.yml logs -f --tail 200
```

停止：
```bash
docker compose -f docker-compose.ghcr.yml down
```
