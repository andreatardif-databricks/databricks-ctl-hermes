# Hermes Data Sandbox 基礎設施部署摘要

**日期：** 2026年2月8日  
**環境：** data-sandbox  
**技術堆疊：** Redpanda 新 VPC 部署

## 📊 部署概覽

- ✅ **51 個資源待新增**
- ⚠️ **1 個資源待變更**（VPC 對等連線標籤更新）
- 🚫 **0 個資源待刪除**

---

## 🏗️ 架構概覽（大樓比喻）

把這個基礎設施想像成一棟**安全的辦公大樓**：

```
🏢 VPC (1) = 大樓本體（10.51.0.0/16）
   │
   ├── 🚪 Internet Gateway (1) = 大樓正門
   │   └── 雙向門：人員可以進出
   │
   ├── 📦 6 個子網路 = 樓層
   │   ├── 3 個公有子網路 = 一樓大廳
   │   │   └── 這裡的資源可以有公開 IP
   │   │
   │   └── 3 個私有子網路 = 辦公樓層（無公開存取）
   │       └── Redpanda 伺服器在這裡工作
   │
   ├── 🛡️ 3 個 NAT 閘道 = 保全人員（位於公有子網路）
   │   └── 📛 3 個彈性 IP = 名牌（固定公開 IP）
   │       └── 保全幫助私有辦公室與外界溝通
   │
   ├── 📋 4 個路由表 = 地圖/GPS 導航
   │   ├── 1 個公有路由表（所有公有子網路共用）
   │   │   └── 簡單：所有流量 → Internet Gateway
   │   │
   │   └── 3 個私有路由表（每個可用區域一個）
   │       ├── 10.51.0.0/16 → local（VPC 內部）
   │       ├── 10.23.0.0/16 → Transit Gateway（到 Chimera Dev）
   │       ├── S3 IP → S3 Gateway Endpoint（快速通道）
   │       └── 其他所有 → NAT Gateway（網際網路）
   │
   ├── 🔗 6 個路由表關聯 = 地圖分發
   │   ├── 把公有地圖發給 3 個公有子網路
   │   └── 把私有地圖發給 3 個私有子網路
   │
   ├── 🚇 7 個 VPC Endpoints = 快速電梯（繞過網際網路）
   │   ├── 1 個 Gateway Endpoint（S3）- 免費，使用路由表
   │   └── 6 個 Interface Endpoints（EC2、SSM 等）- $43.20/月
   │
   └── 🌉 1 個 Transit Gateway 附件 = 通往隔壁大樓的橋樑
       └── 3 個 Transit Gateway 路由（加到 3 個私有路由表）
```

**關鍵流量路徑：**
- 🎯 **到 S3：** 私有子網路 → S3 Gateway Endpoint（完全不經過 NAT！）
- 🎯 **到 PostgreSQL：** 私有子網路 → Transit Gateway → Chimera Dev VPC
- 🎯 **到網際網路：** 私有子網路 → NAT Gateway → Internet Gateway
- 🎯 **VPC 內部：** 直接通信（本地路由）

---

## 📋 資源快速清單

### 網路基礎設施（36 個資源）
- 1 個 VPC（10.51.0.0/16）
- 6 個子網路（3 個公有、3 個私有）
- 1 個網際網路閘道
- 3 個 NAT 閘道
- 3 個彈性 IP
- 4 個路由表
- 6 個路由表關聯
- 4 個路由（1 個網際網路閘道、3 個 NAT 閘道）
- 1 個安全群組（僅 VPC Endpoints）
- 7 個 VPC Endpoints
- 1 個 Transit Gateway 附件
- 3 個 Transit Gateway 路由

### Redpanda 基礎設施（4 個資源）
- 1 個 Redpanda 資源群組
- 1 個 Redpanda 網路（BYOC）
- 1 個 Redpanda 叢集
- 1 個 Redpanda Pipeline

### 儲存（4 個資源）
- 1 個 S3 管理儲存桶
- 2 個 S3 儲存桶配置（版本控制、加密）
- 1 個 DynamoDB 狀態表

### IAM 與安全（3 個資源）
- 1 個 IAM 角色（S3 存取）
- 1 個 IAM 政策（S3 存取）
- 1 個 IAM 政策附件

### 標籤更新（1 個資源）
- 1 個 VPC 對等連線（名稱標籤變更）

---

## 🏗️ 詳細資源說明

### 1. 新 VPC 基礎設施（36 個資源）

#### 核心 VPC 元件（2 個資源）

**什麼是 VPC？**  
虛擬私有雲端（VPC）是 AWS 中您的隔離網路，所有資源都位於其中。可以將其視為您在雲端中的私人資料中心。

**為什麼需要這個 VPC？**  
- Redpanda BYOC（自帶雲端）需要專用 VPC 進行安全隔離
- 將 Redpanda 叢集流量與其他應用程式流量分開
- 允許細粒度的網路控制（路由、安全群組等）
- 提供私有網路空間（10.51.0.0/16 = 65,536 個 IP 位址）

| 資源類型 | 名稱 | CIDR/詳情 |
|---------|------|----------|
| **VPC** | redpanda-cdc-vpc-data-sandbox-vpc | 10.51.0.0/16 |
| **網際網路閘道** | redpanda-cdc-vpc-data-sandbox-igw | 附加到 VPC |

**什麼是網際網路閘道？**  
連接 VPC 到網際網路的閘道。公有子網路中的資源可以使用它與外部世界通訊。

**為什麼需要它？**  
- NAT 閘道需要它來下載軟體更新和修補程式
- 允許 Redpanda 叢集與 Redpanda Cloud 控制平面通訊
- 初始設定和配置下載所需

#### 子網路（6 個資源）

**什麼是子網路？**  
子網路將 VPC 劃分為更小的網路段。每個子網路存在於一個可用區域（AZ）中。

**公有子網路（3 個）：**
- `redpanda-cdc-vpc-data-sandbox-public-subnet-1`（10.51.1.0/24，AZ1）
- `redpanda-cdc-vpc-data-sandbox-public-subnet-2`（10.51.2.0/24，AZ2）
- `redpanda-cdc-vpc-data-sandbox-public-subnet-3`（10.51.3.0/24，AZ3）

**私有子網路（3 個）：**
- `redpanda-cdc-vpc-data-sandbox-private-subnet-1`（10.51.11.0/24，AZ1）
- `redpanda-cdc-vpc-data-sandbox-private-subnet-2`（10.51.12.0/24，AZ2）
- `redpanda-cdc-vpc-data-sandbox-private-subnet-3`（10.51.13.0/24，AZ3）

**為什麼同時需要公有和私有子網路？**
- **公有子網路：** 透過網際網路閘道直接存取網際網路
  - 用途：NAT 閘道（需要公有 IP）
  - 流量：可以從網際網路存取，也可以存取網際網路
  
- **私有子網路：** 無直接網際網路存取（更安全）
  - 用途：Redpanda 叢集節點、敏感資料處理

#### NAT 閘道與彈性 IP（6 個資源）

**什麼是 NAT 閘道？**  
NAT（網路位址轉譯）閘道允許私有子網路中的資源存取網際網路以進行更新/下載，但阻止入站網際網路連線。

**為什麼需要 NAT 閘道？**  
我們的 Redpanda 叢集在私有子網路中執行（為了安全），但仍需要：
- ✅ 下載軟體更新和安全修補程式
- ✅ 與 Redpanda Cloud 控制平面通訊（用於管理）
- ✅ 下載容器映像和相依性
- ✅ 透過網際網路存取 AWS 服務（如果不使用 VPC Endpoints）
- ❌ 但我們不希望網際網路流量直接到達我們的叢集

**類比：**  
將 NAT 閘道視為單向門：
- 內部 → 外部：✅ 允許（Redpanda 可以發出請求）
- 外部 → 內部：❌ 阻止（網際網路無法到達 Redpanda）

**為什麼需要 3 個 NAT 閘道？**  
- **高可用性：** 每個 AZ 需要自己的 NAT 閘道
- **容錯能力：** 如果一個 AZ 失敗，其他 AZ 仍有網際網路存取
- **效能：** 降低跨 AZ 資料傳輸成本

**什麼是彈性 IP？**  
靜態、永久的公有 IP 位址。每個 NAT 閘道需要一個來與網際網路通訊。

**彈性 IP（3 個資源）：**
- `redpanda-cdc-vpc-data-sandbox-nat-eip-1`
- `redpanda-cdc-vpc-data-sandbox-nat-eip-2`
- `redpanda-cdc-vpc-data-sandbox-nat-eip-3`

**NAT 閘道（3 個資源）：**
- `redpanda-cdc-vpc-data-sandbox-nat-gateway-1`（AZ1 + EIP-1）
- `redpanda-cdc-vpc-data-sandbox-nat-gateway-2`（AZ2 + EIP-2）
- `redpanda-cdc-vpc-data-sandbox-nat-gateway-3`（AZ3 + EIP-3）

#### 路由表與路由（14 個資源）

**什麼是路由表？**  
路由表就像您網路流量的 GPS 導航。它們根據目的地 IP 位址告訴流量該往哪裡走。

**為什麼需要不同的路由表？**
- **公有路由表：** 將網際網路流量導向網際網路閘道
- **私有路由表（3 個）：** 將網際網路流量導向 NAT 閘道（每個 AZ 一個）

**路由如何運作：**
```
流量模式：「我想去 8.8.8.8（Google DNS）」

公有子網路路由表：
  └─ 0.0.0.0/0 → 網際網路閘道 → 直接到網際網路 ✅

私有子網路路由表（AZ1）：
  └─ 0.0.0.0/0 → NAT 閘道 1 → 網際網路閘道 → 網際網路 ✅
```

每個 AZ 中的每個私有子網路都指向自己的 NAT 閘道（避免跨 AZ 流量以節省成本）。

**路由表（4 個資源）：**
- `redpanda-cdc-vpc-data-sandbox-public-rt`（1 個公有 - 所有公有子網路共用）
- `redpanda-cdc-vpc-data-sandbox-private-rt-1`（私有 AZ1 → NAT-1）
- `redpanda-cdc-vpc-data-sandbox-private-rt-2`（私有 AZ2 → NAT-2）
- `redpanda-cdc-vpc-data-sandbox-private-rt-3`（私有 AZ3 → NAT-3）

**路由（4 個資源）：**
- 1 個公有路由 → 0.0.0.0/0 透過網際網路閘道（所有網際網路流量）
- 3 個私有路由 → 0.0.0.0/0 透過各自的 NAT 閘道（每個 AZ 的所有網際網路流量）

**路由表關聯（6 個資源）：**
- 3 個公有子網路關聯（將子網路附加到公有路由表）
- 3 個私有子網路關聯（將每個子網路附加到其 AZ 特定的私有路由表）

#### 安全群組（1 個資源）

**什麼是安全群組？**  
安全群組是虛擬防火牆，控制進出 AWS 資源的入站和出站流量。它們在實例級別運作。

**VPC Endpoints 安全群組**（`redpanda-cdc-vpc-data-sandbox-vpc-endpoints-sg`）：
- **目的：** 控制到 VPC endpoints 的流量（私有 AWS 服務連線）
- **入站規則：** 來自 VPC CIDR（10.51.0.0/16）的 HTTPS（443）用於 AWS API 呼叫
- **出站規則：** 所有流量
- **原因：** 允許私有子網路資源安全地呼叫 AWS 服務（S3、Secrets Manager、SSM 等），無需使用網際網路

**關於 Redpanda 節點安全群組的說明：**  
Redpanda 叢集節點也有安全群組，但它是在叢集部署期間**由 Redpanda provider 自動創建**的，未在我們的 Terraform 程式碼中定義。這是 Redpanda BYOC（自帶雲端）托管服務方法的一部分。

#### VPC Endpoints（7 個資源）

**什麼是 VPC Endpoints？**  
VPC Endpoints 允許您的資源私密地連線到 AWS 服務，無需透過網際網路或 NAT 閘道。

**為什麼需要 VPC Endpoints？**
- **安全性：** 流量永遠不會離開 AWS 網路（比網際網路更安全）
- **成本節省：** 避免 NAT 閘道資料傳輸費用（$0.045/GB）
- **效能：** 更低延遲、更快速的連線
- **可靠性：** 不依賴網際網路連線

**成本範例：**  
如果 Redpanda 每月寫入 1TB 到 S3：
- ❌ 透過 NAT 閘道：每月 $45 資料傳輸費
- ✅ 透過 S3 VPC Endpoint：每月 $0（免費！）

**閘道 vs 介面 Endpoints：**
- **閘道：** 免費，用於 S3 和 DynamoDB
- **介面：** 每個 $7.20/月，用於其他 AWS 服務

**創建的 VPC Endpoints：**
1. **S3**（閘道）- 免費，用於 S3 資料寫入
2. **EC2**（介面）- 用於 EC2 API 呼叫
3. **EC2 Messages**（介面）- 用於 Systems Manager Session Manager
4. **Secrets Manager**（介面）- 用於檢索資料庫憑證
5. **SSM**（介面）- 用於 Systems Manager 存取
6. **SSM Messages**（介面）- 用於 Systems Manager Session Manager
7. **STS**（介面）- 用於 AWS Security Token Service（角色擔任）

**每月成本：** 6 個介面 endpoints × $7.20 = 約 $43.20/月

#### Transit Gateway 附件與路由（4 個資源）

**什麼是 Transit Gateway？**  
Transit Gateway 就像「雲端路由器」，連接多個 VPC 和本地網路。將其視為網路集線器，允許不同的網路相互通訊。

**為什麼需要 Transit Gateway？**  
我們的 Redpanda 叢集需要從 Chimera 資料庫讀取資料，該資料庫位於完全不同的 VPC（Chimera Dev VPC）中。沒有 Transit Gateway，這些 VPC 無法通訊。

**我們要解決的問題：**
```
Redpanda VPC（10.51.0.0/16）  ❌  Chimera Dev VPC（10.23.0.0/16）
        ↓                                  ↓
  無法直接通訊！               Transit Gateway 連接它們！
```

**運作方式：**
1. **附件：** 將我們的新 Redpanda VPC 連接到現有的 Transit Gateway
2. **路由：** 新增路由告訴流量「要到達 10.23.0.0/16，請通過 Transit Gateway」
3. **結果：** Redpanda 現在可以連線到 Chimera 資料庫伺服器

**新 VPC 附件（1 個資源）：**
| 元件 | 詳情 |
|------|------|
| **附件** | hermes-data-sandbox-redpanda-cdc-new-tgw-attachment |
| **Transit Gateway ID** | tgw-0249a7fee2d516c33（現有、共用） |
| **VPC CIDR** | 10.51.0.0/16（我們的新 Redpanda VPC） |
| **子網路** | 3 個私有子網路（每個 AZ 一個） |
| **DNS 支援** | 已啟用（允許跨 VPC 的主機名解析） |

**到 Chimera Dev 的路由（3 個路由）：**  
告訴每個私有路由表：「如果要到達 Chimera（10.23.0.0/16），請將流量發送到 Transit Gateway」

- 從 private-rt-1 到 10.23.0.0/16 透過 Transit Gateway 的路由
- 從 private-rt-2 到 10.23.0.0/16 透過 Transit Gateway 的路由
- 從 private-rt-3 到 10.23.0.0/16 透過 Transit Gateway 的路由

**為什麼需要 3 個路由？**  
每個 AZ 的私有路由表都需要自己的路由條目。

---

### 2. Redpanda 基礎設施（4 個資源）

**什麼是 Redpanda？**  
Redpanda 是一個串流資料平台（類似 Kafka，但更快）。我們使用它來即時捕獲資料庫變更（CDC）並將其移動到 S3。

**為什麼選擇 Redpanda Cloud BYOC？**  
BYOC（自帶雲端）意味著：
- ✅ Redpanda 在我們的 AWS 帳戶中執行（我們控制安全性/網路）
- ✅ Redpanda 管理軟體（更新、擴展、監控）
- ✅ 兩全其美：控制 + 便利

#### 資源群組（1 個資源）
**內容：** 相關 Redpanda 資源的邏輯分組  
**原因：** 在 Redpanda Cloud 控制台中組織計費、權限和管理

- **名稱：** chimera-cdc-new-vpc-rg
- **目的：** 將所有 Chimera CDC 資源組合在一起

#### 網路（1 個資源）
**內容：** 告訴 Redpanda Cloud 我們的 AWS 網路基礎設施  
**原因：** Redpanda 需要知道在部署叢集時使用哪個 VPC、子網路和儲存

- **名稱：** chimera-cdc-new-vpc-network
- **類型：** BYOC（自帶雲端）
- **區域：** us-east-1
- **雲端：** AWS
- **客戶管理的資源：** 
  - VPC ARN（來自新 VPC）
  - 3 個私有子網路 ARN
  - DynamoDB 表 ARN（用於叢集狀態）
  - S3 管理儲存桶 ARN

#### 叢集（1 個資源）
**內容：** 實際的 Redpanda 叢集（執行 Redpanda 軟體的運算節點）  
**原因：** 這是執行我們 CDC pipeline 的核心串流平台

| 屬性 | 值 | 含義 |
|------|-----|------|
| **名稱** | chimera-cdc-new-vpc-cluster | 叢集識別符 |
| **類型** | BYOC | 在我們的 AWS 帳戶中執行 |
| **版本** | 25.3.5 | Redpanda 軟體版本 |
| **連線** | 私有 | 無公共網際網路存取（安全） |
| **層級** | tier-2-aws-v3-arm | 中型 ARM 實例（具成本效益） |
| **區域** | use1-az1, use1-az2, use1-az4 | 3 個 AZ 以實現高可用性 |
| **允許刪除** | true | 可以刪除（對 sandbox 安全） |

**此叢集中發生什麼？**
1. 從 Chimera PostgreSQL 資料庫讀取變更
2. 轉換/處理資料
3. 以組織化格式寫入 S3

**標籤：**
- Environment：data-sandbox
- Purpose：chimera-cdc-to-s3

#### Pipeline（1 個資源）
**內容：** CDC 資料 pipeline 配置（來源 → 轉換 → 目的地）  
**原因：** 定義資料如何從 Chimera PostgreSQL 流向 S3

| 屬性 | 值 |
|------|-----|
| **顯示名稱** | chimera-cdc-new-vpc-pipeline |
| **描述** | Chimera PostgreSQL CDC 到 S3 pipeline（直接寫入，無 Kafka） |
| **狀態** | 已停止（初始） |
| **資源** | 1 CPU 核心、2GB 記憶體 |
| **來源** | PostgreSQL（Chimera 資料庫透過 CDC） |
| **目的地** | S3 儲存桶（redpanda-ingest-raw/new-vpc-cdc/） |

**為什麼初始為「已停止」？**  
允許我們在開始資料流之前測試連線和配置。

---

### 3. 儲存（4 個資源）

#### DynamoDB 表（1 個資源）

**內容：** 用於追蹤 Redpanda BYOC 叢集狀態的 DynamoDB 表  
**Redpanda 為什麼需要這個：**
- 儲存叢集中繼資料和配置
- 追蹤叢集健康狀態和狀態
- 協調跨節點的分散式操作
- BYOC 部署所需

- **名稱：** hermes-data-sandbox-redpanda-cluster-state
- **計費模式：** 按請求付費（無固定容量）
- **雜湊鍵：** id（分區鍵）
- **目的：** 追蹤 Redpanda BYOC 叢集狀態和協調

#### S3 管理儲存桶（3 個資源）

**內容：** Redpanda Cloud 用來管理叢集的 S3 儲存桶  
**Redpanda 為什麼需要這個：**
- 儲存叢集配置檔案
- 保存軟體部署產物
- 保留日誌和診斷資訊
- 用於叢集引導和更新

**不用於資料：**  
這不是 CDC 資料的去處。這僅用於基礎設施管理。

**資源：**
1. **S3 儲存桶：** hermes-data-sandbox-redpanda-management
2. **版本控制配置：** 已啟用（可以從意外刪除中恢復）
3. **加密配置：** AES256 伺服器端加密

---

### 4. IAM 與安全（3 個資源）

**什麼是 IAM 角色和政策？**  
IAM（身分識別與存取管理）控制誰可以在 AWS 中做什麼：
- **政策：** 列出允許的操作的文件（例如「可以寫入 S3」）
- **角色：** 可以擔任以獲得這些權限的身分識別

**為什麼需要這些？**  
Redpanda pipeline 需要權限將 CDC 資料寫入 S3 儲存桶。

#### Redpanda S3 存取（3 個資源）

**這會做什麼：**  
授予 Redpanda pipeline 將 CDC 資料寫入 S3 的權限。

**IAM 政策（1 個資源）** - `hermes-data-sandbox-redpanda-s3-access`：
**內容：** 允許的操作清單  
**原因：** 確切定義允許哪些 S3 操作
```json
權限：
- redpanda-ingest-raw 上的 s3:ListBucket、s3:GetBucketLocation
  └─ 原因：Redpanda 需要查看儲存桶是否存在以及位於何處
  
- redpanda-ingest-raw/new-vpc-cdc/* 上的 s3:PutObject、s3:GetObject、s3:DeleteObject
  └─ 原因：寫入 CDC 檔案、讀取它們以進行驗證、清理舊資料
```

**IAM 角色（1 個資源）** - `hermes-data-sandbox-redpanda-s3-access`：
**內容：** Redpanda 擔任以獲得 S3 權限的身分識別  
**原因：** 允許 Redpanda 暫時「成為」此角色並繼承其權限
- 路徑：/service-roles/（組織資料夾）
- 擔任角色政策：Redpanda 服務角色 + EC2 服務可以使用此角色
- 信任：只有符合 `redpanda-*` 或 `hermes-data-sandbox-redpanda-*` 模式的角色

**IAM 角色政策附件（1 個資源）：**
**內容：** 將政策連接到角色  
**原因：** 透過將 S3 存取政策附加到 Redpanda 角色來啟用權限

---

### 5. 標籤更新（1 個資源）

**VPC 對等連線更新：**
- **資源：** estuary-to-default-vpc 對等連線
- **變更：** 名稱標籤從「estuary-to-default-vpc-accepter」更新為「estuary-to-default-vpc」
- **原因：** 標準化命名慣例（無功能影響）

---

## 💰 成本估算

### 每月經常性成本

| 資源類型 | 數量 | 單位成本 | 每月總計 |
|---------|------|---------|---------|
| **NAT 閘道** | 3 | $32.85/月 | **$98.55** |
| **VPC Endpoints（介面）** | 6 | $7.20/月 | **$43.20** |
| **彈性 IP** | 3 | $3.65/月 | **$10.95** |
| **Transit Gateway 附件** | 1 | $5.00/月 | **$5.00** |
| **Redpanda 叢集（tier-2-arm）** | 1 | 約 $200/月* | **$200.00** |
| **資料傳輸** | 變動 | $0.045/GB | **$50-100**（估計） |

**每月總估計成本：** **約 $407-457/月**

*Redpanda 叢集成本為估計值；實際成本取決於吞吐量層級和使用情況。

### 一次性成本
- DynamoDB 表（按請求付費）：低流量時可忽略不計
- S3 儲存桶儲存：約 $0.023/GB/月（取決於資料量）

---

## 🚀 後續步驟

### 部署後

1. **驗證 VPC 設定**
   - 檢查 VPC、子網路和路由表是否正確創建
   - 確認 Transit Gateway 附件已啟用
   - 測試到 Chimera Dev VPC 的連線

2. **配置 Redpanda**
   - Redpanda 叢集將佈建（需要 30-60 分鐘）
   - 驗證叢集處於「就緒」狀態
   - 檢查網路連線

3. **測試 Pipeline**
   - 使用 Chimera 資料庫憑證配置 pipeline
   - 在停止狀態下啟動 pipeline
   - 監控初始 CDC 快照
   - 驗證資料出現在 S3 中

4. **監控與優化**
   - 設定 CloudWatch 警報
   - 監控 NAT 閘道資料傳輸成本
   - 檢視 VPC Flow Logs
   - 在控制台中檢查 Redpanda 指標

---

## 📝 備註

- **安全性：** 所有 Redpanda 資源都在私有子網路中，無直接網際網路存取
- **高可用性：** 分散在 3 個可用區域以實現容錯
- **成本優化：** VPC Endpoints 降低 S3 流量的 NAT 閘道成本
- **可擴展性：** 可以根據需要輕鬆擴展 Redpanda 吞吐量層級

---

## 🔑 關鍵要點

### 部署架構
```
Chimera PostgreSQL (10.23.0.0/16)
        ↓
   Transit Gateway
        ↓
Redpanda 叢集 (10.51.0.0/16 私有子網路)
        ↓
   S3 VPC Endpoint (私有、免費)
        ↓
S3 資料儲存桶 (redpanda-ingest-raw)
```

### 安全特性
- ✅ 無公共網際網路存取（所有資源都在私有子網路中）
- ✅ 透過 VPC Endpoints 對 AWS 服務的私有連線
- ✅ IAM 角色進行細粒度存取控制
- ✅ Transit Gateway 用於安全的跨 VPC 通訊
- ✅ 靜態加密（S3、DynamoDB）
- ✅ 傳輸中加密（HTTPS、TLS）

### 高可用性特性
- ✅ 3 個可用區域（use1-az1、use1-az2、use1-az4）
- ✅ 每個 AZ 的冗餘 NAT 閘道
- ✅ 跨 AZ 的 Redpanda 叢集分佈
- ✅ Transit Gateway 具有內建冗餘
- ✅ S3 和 DynamoDB 自動複製

---

**Terraform 應用指令：**
```bash
cd terraform/accounts/data-sandbox
tofu plan   # 再次檢視
tofu apply  # 應用變更
```

**預估部署時間：**
- Terraform 應用：約 15-20 分鐘（網路基礎設施）
- Redpanda 叢集佈建：約 30-60 分鐘（由 Redpanda Cloud 自動）
- **總計：** 約 45-80 分鐘

---

## ❓ 常見問題

**問：為什麼需要 3 個 NAT 閘道？不能只用一個嗎？**  
答：可以，但會犧牲可用性。如果該 AZ 失敗，所有 3 個私有子網路都會失去網際網路存取。3 個 NAT 閘道提供容錯能力。

**問：VPC Endpoints 真的能節省成本嗎？**  
答：是的！對於 S3 流量，VPC 閘道 Endpoint 是免費的。如果沒有它，所有 S3 流量都會通過 NAT 閘道（$0.045/GB）。對於每月 1TB，這相當於節省 $45。

**問：為什麼 Redpanda 叢集初始狀態為「已停止」？**  
答：允許在開始即時資料流之前進行配置驗證和測試。一旦驗證連線，您可以啟動它。

**問：Transit Gateway 連接安全嗎？**  
答：是的。Transit Gateway 流量保持在 AWS 網路內，永遠不會通過網際網路。它受到安全群組和路由表的保護。

**問：如何監控 Redpanda 叢集？**  
答：Redpanda Cloud 控制台提供即時指標（吞吐量、延遲、錯誤）。您還可以在 AWS 中設定 CloudWatch 警報以進行網路監控。
