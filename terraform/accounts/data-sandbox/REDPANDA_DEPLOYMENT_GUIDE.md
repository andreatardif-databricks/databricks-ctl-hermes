# Redpanda PostgreSQL CDC to S3 - 完整部署指南

## 📋 目錄

1. [架構概覽](#架構概覽)
2. [所需組件清單](#所需組件清單)
3. [必要輸入值清單](#必要輸入值清單)
4. [PostgreSQL IAM 認證設定](#postgresql-iam-認證設定)
5. [部署步驟](#部署步驟)
6. [驗證與測試](#驗證與測試)
7. [故障排除](#故障排除)

---

## 🏗️ 架構概覽

```
┌─────────────────────────────────────────────────────────────────────┐
│                     Chimera Account (533267194638)                  │
│  ┌───────────────────────────────────────────────────────────────┐  │
│  │  PostgreSQL Aurora (RDS)                                      │  │
│  │  - Endpoint: shared-chimera-dev-backend.cluster-ro-...       │  │
│  │  - Database: shared_chimera_db                               │  │
│  │  - User: chimera_data_eng_ro                                 │  │
│  │  - Auth: IAM-based (跨帳號 AssumeRole)                       │  │
│  └───────────────────────────────────────────────────────────────┘  │
│                          ↓ (跨帳號存取 via IAM Role)                 │
└─────────────────────────────────────────────────────────────────────┘
                           ↓
┌─────────────────────────────────────────────────────────────────────┐
│              Data Sandbox Account (851725615284)                    │
│  ┌───────────────────────────────────────────────────────────────┐  │
│  │  Redpanda Cloud Cluster (BYOC)                               │  │
│  │  - Name: ctl-chimera-dev-db                                  │  │
│  │  - Type: BYOC (tier-2-aws-v3-arm)                           │  │
│  │  - Connection: Private                                       │  │
│  │                                                              │  │
│  │  ┌────────────────────────────────────────────────────┐     │  │
│  │  │  Redpanda Connect Pipeline                        │     │  │
│  │  │  1. PostgreSQL CDC Input (IAM Auth)              │     │  │
│  │  │  2. Bloblang Data Transformation                 │     │  │
│  │  │  3. S3 Output (Batched JSON)                     │     │  │
│  │  └────────────────────────────────────────────────────┘     │  │
│  └───────────────────────────────────────────────────────────────┘  │
│                          ↓ (IAM Role 寫入)                          │
│  ┌───────────────────────────────────────────────────────────────┐  │
│  │  AWS S3                                                       │  │
│  │  - Bucket: your-bucket-name                                  │  │
│  │  - Path: chimera-cdc/table=xxx/date=xxx/hour=xxx/           │  │
│  │  - Format: JSON Lines (Batched)                             │  │
│  └───────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────┘
```

---

## 📦 所需組件清單

### 1. **Redpanda 組件**

| 組件 | 用途 | 必要性 |
|------|------|--------|
| Resource Group | 組織資源的邏輯容器 | ✅ 必要 |
| Network | 定義網路環境（BYOC） | ✅ 必要 |
| Cluster | 執行 Redpanda 的運算資源 | ✅ 必要 |
| Pipeline | CDC 資料管道（PostgreSQL → S3） | ✅ 必要 |

### 2. **AWS 組件**

| 組件 | 用途 | 必要性 |
|------|------|--------|
| IAM Role (PostgreSQL) | 跨帳號存取 Chimera DB | ✅ 必要 |
| IAM Role (S3) | Redpanda 寫入 S3 | ✅ 必要 |
| S3 Bucket | 儲存 CDC 資料 | ✅ 必要 |
| Secrets Manager | 儲存憑證 | ⚠️ 建議 |
| VPC (BYOVPC) | 使用現有 VPC | ⚠️ 選用 |

### 3. **PostgreSQL 配置**

| 配置項目 | 說明 | 必要性 |
|---------|------|--------|
| Logical Replication | 啟用 WAL level = logical | ✅ 必要 |
| Publication | 定義要發布的表格 | ✅ 必要 |
| Replication Slot | 追蹤 CDC 進度 | ✅ 必要 |
| User Permissions | REPLICATION + SELECT | ✅ 必要 |

---

## 📝 必要輸入值清單

### ✅ **第一優先級：核心憑證**

```bash
# 1. Redpanda Cloud API 憑證（必須先在 Redpanda Console 手動建立）
# 建立方式：https://cloud.redpanda.com/ → Settings → API Keys → Create API Key
# 建立後儲存到 AWS Secrets Manager：
# aws secretsmanager create-secret \
#     --name redpanda/cloud/api-credentials \
#     --secret-string '{"client_id": "rpk_xxx", "client_secret": "secret_xxx"}' \
#     --region us-east-1
#
# 注意：不需要在 terraform.tfvars 中設定這些值，會自動從 Secrets Manager 讀取

# 2. PostgreSQL 連線字串
postgres_dsn = "postgres://chimera_data_eng_ro@shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com:5432/shared_chimera_db?sslmode=require"

# 3. S3 目標 Bucket
redpanda_s3_bucket = "your-data-lake-bucket"
```

### ⚠️ **第二優先級：基礎配置**

```bash
# 4. 叢集配置
redpanda_cluster_name    = "ctl-chimera-dev-db"
redpanda_throughput_tier = "tier-2-aws-v3-arm"
redpanda_zones           = ["use1-az1"]
```

### 📊 **第三優先級：PostgreSQL CDC 配置**

```bash
# 5. 要監聽的表格
postgres_tables = [
  "public.messages",
  "public.conversations"
]

# 6. CDC 設定
postgres_slot_name        = "redpanda_chimera_cdc_slot"
postgres_publication_name = "redpanda_chimera_pub"
postgres_snapshot_mode    = "initial" # 或 "never"

# 7. IAM 跨帳號存取
postgres_use_iam_auth          = true
chimera_cross_account_role_arn = "arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
chimera_external_id            = "hermes-sandbox-chimera-access"
```

### 🔧 **第四優先級：S3 和 Pipeline 調優**

```bash
# 8. S3 配置
redpanda_s3_path_prefix      = "chimera-cdc"
redpanda_s3_use_iam_role     = true
redpanda_s3_batching_count   = 1000
redpanda_s3_batching_period  = "60s"

# 9. Pipeline 資源
redpanda_pipeline_memory = "2Gi"
redpanda_pipeline_cpu    = "1000m"
redpanda_pipeline_state  = "stopped" # 部署後手動啟動
```

---

## 🔐 PostgreSQL IAM 認證設定

### **為什麼使用 IAM 認證？**

✅ **優點：**
- 無需管理密碼
- 自動輪換（token 每 15 分鐘過期）
- 整合 AWS IAM 權限管理
- 符合安全最佳實踐

❌ **密碼認證的缺點：**
- 需要手動輪換
- 密碼可能洩漏
- 需要額外的 secrets 管理

### **IAM 認證架構**

```
┌──────────────────────────────────────────────────────────────┐
│ 1. Redpanda Pipeline 使用 IAM Role                           │
│    Role: hermes-data-sandbox-chimera-db-access               │
└──────────────────────────────────────────────────────────────┘
                           ↓
┌──────────────────────────────────────────────────────────────┐
│ 2. Assume 跨帳號 Role（使用 External ID）                     │
│    Target: arn:aws:iam::533267194638:role/chimera-dev-...   │
│    External ID: hermes-sandbox-chimera-access                │
└──────────────────────────────────────────────────────────────┘
                           ↓
┌──────────────────────────────────────────────────────────────┐
│ 3. 生成 RDS IAM Auth Token                                   │
│    aws rds generate-db-auth-token                            │
│    Token 有效期: 15 分鐘                                      │
└──────────────────────────────────────────────────────────────┘
                           ↓
┌──────────────────────────────────────────────────────────────┐
│ 4. 使用 Token 連接 PostgreSQL                                │
│    PGPASSWORD=$TOKEN psql -h ... -U chimera_data_eng_ro     │
└──────────────────────────────────────────────────────────────┘
```

### **PostgreSQL 端設定步驟**

#### **步驟 1：啟用邏輯複製**

```sql
-- 在 RDS Parameter Group 中設定
-- rds.logical_replication = 1

-- 重啟資料庫後驗證
SHOW wal_level;
-- 應該顯示 'logical'
```

#### **步驟 2：建立 IAM 認證使用者**

```sql
-- 建立使用者（需要 RDS 主帳號）
CREATE USER chimera_data_eng_ro;

-- 授予 RDS IAM 認證權限
GRANT rds_iam TO chimera_data_eng_ro;

-- 授予資料庫權限
GRANT CONNECT ON DATABASE shared_chimera_db TO chimera_data_eng_ro;

-- 授予 schema 權限
GRANT USAGE ON SCHEMA public TO chimera_data_eng_ro;

-- 授予表格 SELECT 權限
GRANT SELECT ON ALL TABLES IN SCHEMA public TO chimera_data_eng_ro;

-- 授予未來表格的權限
ALTER DEFAULT PRIVILEGES IN SCHEMA public 
GRANT SELECT ON TABLES TO chimera_data_eng_ro;

-- 授予複製權限（CDC 需要）
ALTER USER chimera_data_eng_ro WITH REPLICATION;
```

#### **步驟 3：建立 Publication 和 Replication Slot**

```sql
-- 連接到目標資料庫
\c shared_chimera_db

-- 建立 publication（發布要監聽的表格）
CREATE PUBLICATION redpanda_chimera_pub FOR TABLE 
    public.messages,
    public.conversations,
    public.users;

-- 或者發布所有表格
-- CREATE PUBLICATION redpanda_chimera_pub FOR ALL TABLES;

-- 建立 replication slot
SELECT pg_create_logical_replication_slot(
    'redpanda_chimera_cdc_slot',
    'pgoutput'
);

-- 驗證
SELECT * FROM pg_replication_slots WHERE slot_name = 'redpanda_chimera_cdc_slot';
```

#### **步驟 4：測試 IAM 認證**

```bash
# 從 data-sandbox EC2 測試
# 1. Assume role
TEMP_CREDS=$(aws sts assume-role \
    --role-arn "arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro" \
    --role-session-name "test-$(date +%s)" \
    --external-id "hermes-sandbox-chimera-access" \
    --output json)

export AWS_ACCESS_KEY_ID=$(echo "$TEMP_CREDS" | jq -r '.Credentials.AccessKeyId')
export AWS_SECRET_ACCESS_KEY=$(echo "$TEMP_CREDS" | jq -r '.Credentials.SecretAccessKey')
export AWS_SESSION_TOKEN=$(echo "$TEMP_CREDS" | jq -r '.Credentials.SessionToken')

# 2. 生成 token
DB_TOKEN=$(aws rds generate-db-auth-token \
    --hostname shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com \
    --port 5432 \
    --region us-east-1 \
    --username chimera_data_eng_ro)

# 3. 測試連接
PGPASSWORD="$DB_TOKEN" psql \
    -h shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com \
    -U chimera_data_eng_ro \
    -d shared_chimera_db \
    -c "SELECT current_user, current_database();"
```

### **Pipeline YAML 中的 IAM 認證配置**

在 `templates/postgres_cdc_to_s3.yaml` 中已經配置：

```yaml
input:
  postgres_cdc:
    dsn: "postgres://chimera_data_eng_ro@endpoint:5432/db?sslmode=require"
    
    # IAM 認證配置
    aws_iam_authentication:
      enabled: true
      region: "us-east-1"
      assume_role:
        role_arn: "arn:aws:iam::533267194638:role/..."
        external_id: "hermes-sandbox-chimera-access"
```

### **密碼認證的替代方案（不建議）**

如果無法使用 IAM 認證，可以使用密碼：

```yaml
input:
  postgres_cdc:
    # 使用完整的 DSN 包含密碼
    dsn: "postgres://username:password@endpoint:5432/db?sslmode=require"
    
    # 或從 secrets 讀取
    dsn: "${CHIMERA_DEV_DSN}"  # 從環境變數或 Redpanda secrets 讀取
```

---

## 🚀 部署步驟

### **前置準備**

1. **安裝工具**
```bash
# Terraform
brew install terraform

# AWS CLI
brew install awscli

# jq（處理 JSON）
brew install jq
```

2. **設定 AWS 憑證**
```bash
aws configure --profile data-sandbox
# 輸入 Access Key ID
# 輸入 Secret Access Key
# Region: us-east-1
```

3. **獲取 Redpanda Cloud 憑證**
- 登入 https://cloud.redpanda.com/
- 前往 Settings → API Keys
- 建立新的 API Key
- 記錄 Client ID 和 Client Secret

### **步驟 1：準備配置檔案**

```bash
cd /Users/mchen/hermes/terraform/accounts/data-sandbox

# 複製範例檔案
cp terraform.tfvars.example terraform.tfvars

# 編輯配置
vim terraform.tfvars
```

填入以下**必要值**：
```hcl
# Redpanda Cloud 憑證
redpanda_client_id     = "rpk_xxxxxxxxxxxxx"
redpanda_client_secret = "secret_xxxxxxxxxxxxx"

# 使用者密碼（建議使用強密碼）
redpanda_pipeline_user_password = "YOUR_STRONG_PASSWORD_HERE"

# PostgreSQL DSN
postgres_dsn = "postgres://chimera_data_eng_ro@shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com:5432/shared_chimera_db?sslmode=require"

# S3 Bucket
redpanda_s3_bucket = "your-bucket-name"

# Chimera 跨帳號
chimera_cross_account_role_arn = "arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
```

### **步驟 2：初始化 Terraform**

```bash
# 初始化 provider
terraform init

# 驗證配置
terraform validate
```

### **步驟 3：規劃部署**

```bash
# 查看將要建立的資源
terraform plan -out=tfplan

# 檢查輸出，確認：
# - Resource Group: 1 個
# - Network: 1 個
# - Cluster: 1 個
# - Topic: 1 個
# - User: 1 個
# - ACL: 4 個
# - Pipeline: 1 個
# - IAM Role: 1-2 個（如果使用 IAM）
```

### **步驟 4：部署**

```bash
# 執行部署
terraform apply tfplan

# 預計耗時：30-60 分鐘（叢集建立需要時間）
```

### **步驟 5：驗證部署**

```bash
# 查看輸出
terraform output

# 重要輸出：
# - redpanda_cluster_api_url
# - redpanda_kafka_brokers
# - redpanda_pipeline_id
# - redpanda_pipeline_state
```

### **步驟 6：啟動 Pipeline**

```bash
# Pipeline 預設是 stopped 狀態
# 啟動方式 1：透過 Terraform
# 修改 terraform.tfvars
redpanda_pipeline_state = "running"

terraform apply

# 或方式 2：透過 Redpanda Console
# 登入 https://cloud.redpanda.com/
# 前往 Connect → Pipelines
# 找到 chimera-dev-cdc-to-s3
# 點擊 Start
```

---

## ✅ 驗證與測試

### **1. 驗證 PostgreSQL 連接**

```bash
# SSH 到 EC2
aws ssm start-session --target i-0260f5715b2e32b55 --profile data-sandbox

# 執行測試腳本
cd /home/ec2-user
./test-chimera-connection.sh
```

### **2. 檢查 Pipeline 狀態**

```bash
# 透過 Terraform
terraform output redpanda_pipeline_state

# 或透過 Redpanda Console
# https://cloud.redpanda.com/ → Connect → Pipelines
```

### **3. 監控資料流**

```bash
# 查看 S3 中的資料
aws s3 ls s3://your-bucket/chimera-cdc/ --recursive --profile data-sandbox

# 應該看到類似結構：
# chimera-cdc/table=messages/date=2026-01-23/hour=14/data-1706023456.json
# chimera-cdc/table=conversations/date=2026-01-23/hour=14/data-1706023457.json
```

### **4. 驗證 CDC 資料**

```bash
# 下載並查看一個檔案
aws s3 cp s3://your-bucket/chimera-cdc/table=messages/date=2026-01-23/hour=14/data-xxx.json - \
    --profile data-sandbox | jq .

# 應該看到 JSON 格式的資料：
# {
#   "event_id": "...",
#   "cdc_operation": "CREATE",
#   "source": { "table": "messages", ... },
#   "data": { ... }
# }
```

### **5. 測試 CDC 變更捕獲**

```sql
-- 在 PostgreSQL 中插入測試資料
INSERT INTO public.messages (content, user_id) VALUES ('Test message', 123);

-- 幾秒後，檢查 S3 是否有新資料
aws s3 ls s3://your-bucket/chimera-cdc/table=messages/ --recursive --profile data-sandbox
```

---

## 🔧 故障排除

### **問題 1：Pipeline 無法啟動**

**症狀**：Pipeline 狀態停留在 "Stopped"

**可能原因**：
1. PostgreSQL 連接失敗
2. IAM 權限不足
3. Replication slot 不存在

**解決方案**：
```bash
# 1. 檢查 Pipeline 日誌
# 在 Redpanda Console → Connect → Pipelines → 點擊 pipeline → Logs

# 2. 測試 PostgreSQL 連接
# 在 EC2 上執行
./test-chimera-connection.sh

# 3. 驗證 replication slot
psql -h ... -U chimera_data_eng_ro -d shared_chimera_db \
    -c "SELECT * FROM pg_replication_slots WHERE slot_name = 'redpanda_chimera_cdc_slot';"
```

### **問題 2：S3 寫入失敗**

**症狀**：Pipeline 運行但 S3 沒有資料

**可能原因**：
1. S3 IAM 權限不足
2. S3 bucket 不存在
3. 批次處理尚未觸發

**解決方案**：
```bash
# 1. 檢查 IAM 權限
aws s3 ls s3://your-bucket --profile data-sandbox

# 2. 檢查 Pipeline 配置
terraform output redpanda_connection_info

# 3. 降低批次閾值測試
# 修改 terraform.tfvars
redpanda_s3_batching_count  = 10  # 從 1000 降到 10
redpanda_s3_batching_period = "10s"  # 從 60s 降到 10s
```

### **問題 3：IAM 認證失敗**

**症狀**：錯誤訊息 "password authentication failed"

**可能原因**：
1. IAM role 無法 assume
2. External ID 不正確
3. RDS IAM 認證未啟用

**解決方案**：
```bash
# 1. 手動測試 assume role
aws sts assume-role \
    --role-arn "arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro" \
    --role-session-name "test" \
    --external-id "hermes-sandbox-chimera-access"

# 2. 檢查 PostgreSQL 使用者
psql ... -c "SELECT usename, useconfig FROM pg_user WHERE usename = 'chimera_data_eng_ro';"

# 3. 暫時改用密碼認證測試
# 修改 terraform.tfvars
postgres_use_iam_auth = false
postgres_dsn = "postgres://user:password@endpoint:5432/db?sslmode=require"
```

### **問題 4：資料延遲過高**

**症狀**：CDC 資料延遲數分鐘甚至數小時

**可能原因**：
1. 批次處理設定過大
2. Pipeline 資源不足
3. S3 寫入速度慢

**解決方案**：
```hcl
# 修改 terraform.tfvars

# 1. 降低批次大小
redpanda_s3_batching_count  = 100  # 降低到 100
redpanda_s3_batching_period = "10s"  # 降低到 10 秒

# 2. 增加 Pipeline 資源
redpanda_pipeline_memory = "4Gi"  # 從 2Gi 增加到 4Gi
redpanda_pipeline_cpu    = "2000m"  # 從 1000m 增加到 2000m

# 3. 使用 S3 加速端點（如果可用）
```

---

## 📞 支援與文件

- **Redpanda 文件**: https://docs.redpanda.com/
- **Redpanda Console**: https://cloud.redpanda.com/
- **AWS RDS IAM 認證**: https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/UsingWithRDS.IAMDBAuth.html
- **PostgreSQL CDC**: https://www.postgresql.org/docs/current/logical-replication.html

---

## 🎉 完成

恭喜！您已經成功部署 Redpanda PostgreSQL CDC to S3 管道。

資料流程：
```
PostgreSQL → Redpanda Connect → S3 (JSON Lines, Partitioned)
```

現在您可以：
1. ✅ 即時捕獲 PostgreSQL 資料變更
2. ✅ 自動寫入 S3 進行長期儲存
3. ✅ 使用分區路徑方便查詢
4. ✅ 整合到您的資料湖架構
