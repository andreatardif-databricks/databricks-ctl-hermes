# 🎯 Redpanda Terraform 配置總結

## 📁 已建立的檔案

| 檔案 | 用途 | 必要性 |
|------|------|--------|
| `redpanda.tf` | 主要 Redpanda 資源定義（4 個核心組件） | ✅ 必要 |
| `redpanda_variables.tf` | 所有 Redpanda 變數定義 | ✅ 必要 |
| `redpanda_outputs.tf` | 輸出值定義 | ✅ 必要 |
| `templates/postgres_cdc_to_s3.yaml` | Pipeline 配置模板 | ✅ 必要 |
| `terraform.tfvars.example` | 配置值範例 | ⚠️ 參考 |
| `REDPANDA_DEPLOYMENT_GUIDE.md` | 完整部署指南 | 📖 文件 |
| `providers.tf` | Provider 配置（已更新）| ✅ 必要 |
| `versions.tf` | Terraform 版本要求（已更新）| ✅ 必要 |

---

## 🔑 必須提供的關鍵值清單

### **第一優先級（立即需要）**

```bash
# 1. Redpanda Cloud API 憑證（必須在 Redpanda Console 手動建立，然後儲存到 AWS Secrets Manager）
# 建立步驟：
# 1. 登入 https://cloud.redpanda.com/
# 2. Settings → API Keys → Create API Key
# 3. 使用 AWS CLI 儲存到 Secrets Manager：
#    aws secretsmanager create-secret \
#        --name redpanda/cloud/api-credentials \
#        --secret-string '{"client_id": "rpk_xxx", "client_secret": "secret_xxx"}'

# 2. PostgreSQL 連線字串
postgres_dsn = "postgres://chimera_data_eng_ro@shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com:5432/shared_chimera_db?sslmode=require"

# 3. S3 目標 Bucket
redpanda_s3_bucket = "your-bucket-name"
```

### **第二優先級（配置調整）**

```bash
# 5. 要監聽的 PostgreSQL 表格
postgres_tables = ["public.messages", "public.conversations"]

# 6. Chimera 跨帳號 IAM Role
chimera_cross_account_role_arn = "arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
chimera_external_id = "hermes-sandbox-chimera-access"

# 7. PostgreSQL CDC 設定
postgres_slot_name = "redpanda_chimera_cdc_slot"
postgres_publication_name = "redpanda_chimera_pub"
```

### **第三優先級（使用預設值即可）**

- 叢集配置：已預設為您提供的值
- Topic 配置：已預設為您提供的值
- Pipeline 資源：已根據最佳實踐設定

---

## 🏗️ PostgreSQL IAM 認證的最佳實踐

### ✅ **推薦：使用 IAM 認證**

**優點：**
- 🔐 無需管理密碼
- 🔄 自動輪換（token 每 15 分鐘更新）
- 🛡️ 整合 AWS IAM 權限管理
- ✨ 符合安全最佳實踐

**配置方式：**
```hcl
# terraform.tfvars
postgres_use_iam_auth = true
chimera_cross_account_role_arn = "arn:aws:iam::533267194638:role/..."
chimera_external_id = "hermes-sandbox-chimera-access"

# DSN 不包含密碼
postgres_dsn = "postgres://username@host:5432/db?sslmode=require"
```

**認證流程：**
```
Redpanda Pipeline 
  → Assume Chimera Cross-Account Role (使用 External ID)
  → 生成 RDS IAM Auth Token (有效期 15 分鐘)
  → 連接 PostgreSQL (使用 Token 作為密碼)
```

### ⚠️ **備用方案：密碼認證**

僅在無法使用 IAM 認證時採用：

```hcl
# terraform.tfvars
postgres_use_iam_auth = false

# DSN 包含密碼（從 Secrets Manager 讀取）
postgres_dsn = "postgres://username:${PASSWORD}@host:5432/db?sslmode=require"

# 或使用 Redpanda Secrets
# 在 Redpanda Console 建立 secret: CHIMERA_DEV_DSN
postgres_dsn = "$${CHIMERA_DEV_DSN}"
```

---

## 📦 完整組件清單

### **Redpanda 組件（自動建立）**

1. ✅ **Resource Group** - `chimera-cdc-resource-group`
   - 用途：組織所有資源

2. ✅ **Network** - `private-network-ctl-chimera-dev-db`
   - 用途：定義網路環境
   - 類型：BYOC (Private)

3. ✅ **Cluster** - `ctl-chimera-dev-db`
   - 用途：執行 Redpanda 的運算資源
   - 規格：tier-2-aws-v3-arm
   - 節點數：3
   - 版本：25.3.5

4. ✅ **Pipeline** - `chimera-dev-cdc-to-s3`
   - 輸入：PostgreSQL CDC（IAM 認證）
   - 處理：Bloblang 資料轉換和標準化
   - 輸出：S3 批次寫入（JSON Lines）
   - 資源：2Gi Memory / 1000m CPU

### **AWS 組件（需手動確認）**

1. ⚠️ **S3 Bucket** - 確保存在且有寫入權限
2. ⚠️ **IAM Role (S3)** - Redpanda 寫入 S3 的權限
3. ⚠️ **IAM Role (PostgreSQL)** - 跨帳號存取 Chimera
4. ⚠️ **Secrets Manager** - 儲存憑證（選用）

### **PostgreSQL 配置（需手動設定）**

1. ⚠️ **Logical Replication** - `wal_level = logical`
2. ⚠️ **Publication** - 定義要發布的表格
3. ⚠️ **Replication Slot** - 追蹤 CDC 進度
4. ⚠️ **User Permissions** - REPLICATION + SELECT

---

## 🚀 快速開始步驟

### **1. 準備配置**

```bash
cd /Users/mchen/hermes/terraform/accounts/data-sandbox

# 複製範例檔案
cp terraform.tfvars.example terraform.tfvars

# 編輯並填入必要值
vim terraform.tfvars
```

### **2. 設定 PostgreSQL**

```sql
-- 在 Chimera PostgreSQL 執行

-- 建立 publication
CREATE PUBLICATION redpanda_chimera_pub FOR TABLE 
    public.messages,
    public.conversations;

-- 建立 replication slot
SELECT pg_create_logical_replication_slot(
    'redpanda_chimera_cdc_slot',
    'pgoutput'
);

-- 驗證
SELECT * FROM pg_replication_slots 
WHERE slot_name = 'redpanda_chimera_cdc_slot';
```

### **3. 部署 Redpanda**

```bash
# 初始化
terraform init

# 規劃
terraform plan -out=tfplan

# 部署（預計 30-60 分鐘）
terraform apply tfplan

# 查看輸出
terraform output
```

### **4. 啟動 Pipeline**

```bash
# 方式 1：修改 terraform.tfvars
redpanda_pipeline_state = "running"
terraform apply

# 方式 2：在 Redpanda Console 手動啟動
# https://cloud.redpanda.com/ → Connect → Pipelines
```

### **5. 驗證資料流**

```bash
# 檢查 S3
aws s3 ls s3://your-bucket/chimera-cdc/ --recursive

# 下載並查看資料
aws s3 cp s3://your-bucket/chimera-cdc/.../data-xxx.json - | jq .
```

---

## 📊 資料流架構

```
┌─────────────────────────────────────────────────────────┐
│ PostgreSQL (Chimera Account 533267194638)            │
│ • Host: shared-chimera-dev-backend.cluster-ro-...      │
│ • Database: shared_chimera_db                          │
│ • Tables: messages, conversations                      │
│ • Auth: IAM (推薦) - 跨帳號 AssumeRole                │
└─────────────────────────────────────────────────────────┘
                    ↓ (CDC - Logical Replication)
┌─────────────────────────────────────────────────────────┐
│ Redpanda Connect Pipeline (Data Sandbox Account)     │
│ • Input: postgres_cdc (說明 IAM auth)               │
│ • Processing (Bloblang):                               │
│   - 資料標準化（flatten nested JSON）               │
│   - CDC 元資料提取（op, timestamp, lsn）            │
│   - 分區資訊生成（table, date, hour）             │
│ • Output: aws_s3 (批次寫入，不經過 Kafka Topic） │
└─────────────────────────────────────────────────────────┘
                    ↓ (批次：1000 筆或 60 秒或 10MB)
┌─────────────────────────────────────────────────────────┐
│ AWS S3 (Data Sandbox Account)                        │
│ • Bucket: your-bucket-name                             │
│ • Path Pattern:                                        │
│   chimera-cdc/                                         │
│   └── table=messages/                                  │
│       └── date=2026-01-24/                            │
│           └── hour=14/                                │
│               └── data-1706023456.json                │
│ • Format: JSON Lines (每個檔案包含多筆記錄)             │
│ • Partition: 按 table, date, hour 分區                 │
└─────────────────────────────────────────────────────────┘
```

---

## 🔧 調優建議

### **低延遲場景（即時處理）**

```hcl
# terraform.tfvars
redpanda_s3_batching_count  = 100    # 降低批次大小
redpanda_s3_batching_period = "10s"  # 縮短時間間隔
redpanda_pipeline_memory    = "4Gi"  # 增加記憶體
redpanda_pipeline_cpu       = "2000m" # 增加 CPU
```

### **高吞吐量場景（大量資料）**

```hcl
# terraform.tfvars
redpanda_s3_batching_count  = 5000   # 增加批次大小
redpanda_s3_batching_period = "120s" # 延長時間間隔
redpanda_s3_batching_size   = 52428800 # 50MB
redpanda_pipeline_memory    = "8Gi"  # 大幅增加記憶體
redpanda_pipeline_cpu       = "4000m" # 4 CPU 核心
```

### **成本優化場景**

```hcl
# terraform.tfvars
redpanda_s3_batching_count  = 10000  # 大批次
redpanda_s3_batching_period = "300s" # 5 分鐘
redpanda_pipeline_memory    = "1Gi"  # 降低記憶體
redpanda_pipeline_cpu       = "500m" # 降低 CPU
```

---

## 📞 支援資源

- **完整部署指南**: [REDPANDA_DEPLOYMENT_GUIDE.md](REDPANDA_DEPLOYMENT_GUIDE.md)
- **Redpanda 文件**: https://docs.redpanda.com/
- **Redpanda Console**: https://cloud.redpanda.com/
- **AWS RDS IAM 認證**: https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/UsingWithRDS.IAMDBAuth.html

---

## ✅ 檢查清單

部署前確認：

- [ ] 已在 Redpanda Cloud Console 建立 API 憑證
- [ ] 已將 API 憑證儲存到 AWS Secrets Manager（redpanda/cloud/api-credentials）
- [ ] PostgreSQL 已啟用 logical replication (wal_level = logical)
- [ ] PostgreSQL publication 已建立（CREATE PUBLICATION ...）
- [ ] PostgreSQL replication slot 已建立（pg_create_logical_replication_slot）
- [ ] PostgreSQL IAM 認證已設定（GRANT rds_iam TO user）
- [ ] Chimera 跨帳號 IAM Role 已配置並測試
- [ ] S3 bucket 已建立並可寫入
- [ ] Redpanda S3 IAM role 已配置
- [ ] 已複製 `terraform.tfvars.example` 為 `terraform.tfvars`
- [ ] 已填入所有必要值（postgres_dsn, postgres_tables, redpanda_s3_bucket）
- [ ] 已執行 `terraform plan` 檢查

部署後驗證：

- [ ] Redpanda cluster 狀態為 Running
- [ ] Pipeline 狀態為 Running
- [ ] S3 中有資料產生（檢查 chimera-cdc/ 路徑）
- [ ] CDC 變更能被即時捕獲（在 PostgreSQL 中 INSERT/UPDATE/DELETE）
- [ ] 資料格式正確（JSON Lines）
- [ ] 分區結構符合預期（table=xxx/date=xxx/hour=xxx/）
- [ ] Pipeline logs 無錯誤（在 Redpanda Console 查看）
- [ ] PostgreSQL replication slot 正常進行（查詢 pg_replication_slots）

---

🎉 **準備就緒！開始部署您的 Redpanda CDC Pipeline！**
