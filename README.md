# TimescaleDB Compose Stack

Docker Compose cấu hình sẵn TimescaleDB/PostgreSQL với bộ tham số tối ưu hoá cho workload phân tích. File `docker-compose.yml` mới được module hoá để có thể tái sử dụng trên nhiều môi trường (dev/staging/prod) và nhiều server khác nhau chỉ bằng cách thay biến môi trường.

---

## Thư mục & file chính

- `docker-compose.yml`: mô-đun hoá service TimescaleDB với YAML anchor.
- `compose.env.example`: biến Compose cấp hạ tầng (tên stack, port, bộ nhớ, mount).
- `config/common.env`: biến chung áp dụng cho mọi môi trường (user, timezone, ...).
- `config/<env>.env`: override cho từng môi trường (`dev`, `staging`, `prod`, ...).
- `initdb/`: (tùy chọn) script `.sql` hoặc `.sh` tự động chạy khi container khởi tạo.
- `data/`: volume mặc định chứa dữ liệu PostgreSQL (có thể thay đổi qua biến).

---

## Yêu cầu

- Docker 24+ và Docker Compose Plugin 2.20+ (hoặc Docker Desktop mới nhất).
- Quyền ghi vào thư mục dự án để Docker tạo volume/bind mount.

---

## Chuẩn bị cấu hình

1. **Tạo file `.env` cho Compose**

   ```bash
   cp compose.env.example .env
   ```

   Cập nhật các biến sau theo server của bạn:

   - `STACK_NAME`: prefix giúp phân biệt nhiều stack trên cùng host.
   - `DEPLOY_ENV`: tên môi trường sẽ được dùng để chọn file `config/<env>.env`.
   - `POSTGRES_PORT`: port host expose.
   - `HOST_DATA_DIR`, `HOST_INITDB_DIR`: đường dẫn bind mount (có thể là NFS/EBS...).

2. **Thiết lập biến ứng dụng**

   - Giữ nguyên `config/common.env` cho các biến cố định (user, timezone...).
   - Tạo/cập nhật file `config/<env>.env` tương ứng với `DEPLOY_ENV`.
   - Ví dụ tạo môi trường mới tên `prod-hcm`:

     ```bash
     cp config/prod.env config/prod-hcm.env
     # chỉnh sửa user/password/db name riêng
     ```

3. **(Tuỳ chọn) Script khởi tạo**

   - Thêm script SQL/Shell vào `initdb/`. Chúng chạy một lần khi volume dữ liệu mới.

---

## Triển khai

```bash
docker compose up -d
```

- Docker tự đọc `.env`, sau đó nạp lần lượt `config/common.env` và `config/<DEPLOY_ENV>.env`.
- Container chính có tên `STACK_NAME-DEPLOY_ENV` để dễ nhận diện.
- Kiểm tra trạng thái:

```bash
docker compose ps
docker compose logs -f timescaledb-primary
```

---

## Mở rộng cho nhiều server / dự án

- **Nhiều môi trường trên cùng host**: tạo nhiều bản `.env` (ví dụ `.env.dev`, `.env.prod`) rồi export khi chạy:

  ```bash
  cp compose.env.example .env.dev
  cp compose.env.example .env.prod
  # chỉnh sửa từng file sau đó
  DOCKER_DEFAULT_PLATFORM=linux/amd64 docker compose --env-file .env.dev up -d
  DOCKER_DEFAULT_PLATFORM=linux/amd64 docker compose --env-file .env.prod up -d
  ```

- **Nhiều server cấu hình khác nhau**: chỉ cần copy repo, cập nhật `.env` + `config/<env>.env` theo thông số phần cứng (RAM, port, storage path). Bạn cũng có thể đặt biến `STACK_NAME` khác nhau để tránh trùng container khi deploy trên cùng host.

- **Nhiều instance trong cùng stack**: nhân bản service `timescaledb-primary` trong `docker-compose.yml`, đổi tên service/port, và gán env file khác (ví dụ `config/prod-hn.env`, `config/prod-hcm.env`). Nhờ YAML anchor `x-timescaledb-service`, mọi thông số tuning vẫn được giữ đồng nhất.

---

## Tuỳ chỉnh nhanh

- **Thay đổi tài nguyên**: sửa các biến `POSTGRES_MEMORY_*`, `POSTGRES_SHM_SIZE`, `POSTGRES_NOFILE_LIMIT` trong `.env`.
- **Chỉnh port**: cập nhật `POSTGRES_PORT`.
- **Mount dữ liệu nơi khác**: chỉnh `HOST_DATA_DIR` và `HOST_INITDB_DIR`.
- **Thêm biến PostgreSQL**: đặt trong `config/common.env` (áp dụng toàn bộ) hoặc `config/<env>.env` (chỉ môi trường đó).

### Gợi ý chọn cấu hình theo phần cứng

| Thành phần | Gợi ý | Cách chọn nhanh |
|------------|-------|-----------------|
| `POSTGRES_MEMORY_LIMIT` | Giới hạn RAM tối đa container được cấp | ≈ 60–70% tổng RAM host. Ví dụ host 8GB → đặt 5G. |
| `POSTGRES_MEMORY_RESERVATION` | Mức RAM Docker đảm bảo luôn còn | ≈ 30–40% tổng RAM host để tránh OOM khi host chạy nhiều service. |
| `POSTGRES_SHM_SIZE` | Dung lượng `/dev/shm` để Postgres dùng shared buffers | ≥ kích thước `shared_buffers` (mặc định 256MB). Nếu tăng `shared_buffers` lên 1GB thì nên set `POSTGRES_SHM_SIZE=1g`. |
| `POSTGRES_NOFILE_LIMIT` | File descriptor tối đa | Ít nhất 2–4× số kết nối tối đa bạn dự tính (`max_connections`). Nếu chưa rõ, giữ 262144 là đủ rộng. |
| `TIMESCALEDB_TAG` | Phiên bản TimescaleDB/Postgres | Dùng tag theo phiên bản Postgres bạn cần, ví dụ `latest-pg16` nếu muốn PG16. |
| `STACK_NAME` | Prefix container/volume | Chọn tên gắn với dự án/môi trường để dễ nhận diện khi có nhiều stack. |

> Tip: Sau khi chỉnh `.env`, chạy `docker compose config` để xem giá trị thực tế mà Docker nhận, tránh lỗi chính tả biến.

---

## Kiểm thử & giám sát

- Healthcheck sẵn (`pg_isready`) bảo đảm container chỉ được xem là healthy khi kết nối được.
- Bật `pg_stat_statements`, `track_io_timing` để theo dõi hiệu năng. Kết hợp với công cụ như `psql`, `pgAdmin`, Grafana để giám sát sâu hơn.

---

## Gỡ lỗi thường gặp

| Triệu chứng | Cách xử lý |
|-------------|------------|
| Không chọn được file env | Đảm bảo `DEPLOY_ENV` tồn tại, ví dụ `config/dev.env`. |
| Container restart liên tục | Kiểm tra log `docker compose logs -f timescaledb-primary`, xem có sai mật khẩu/permission mount. |
| Không truy cập được từ ngoài | Mở firewall port `POSTGRES_PORT` và chắc chắn không có service khác dùng chung port. |
| Script init chạy lại mỗi lần | Chỉ xảy ra khi volume `HOST_DATA_DIR` trống. Sau khi dữ liệu tồn tại, script sẽ bỏ qua. |

---

## Dọn dẹp

```bash
docker compose down          # dừng container
docker compose down -v       # dừng + xoá volume (mất dữ liệu!)
```

---

## Đóng góp

Issue/Pull Request rất hoan nghênh. Khi tạo PR, vui lòng mô tả rõ môi trường bạn đã test (dev/staging/prod) và thay đổi cấu hình liên quan. 
