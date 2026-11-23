# Slay the Spire 2 Trainer cho macOS

Công cụ dòng lệnh viết bằng Go để xem và chỉnh gold của run solo. Trainer tự tìm file `current_run.save` của Save Profile đang chọn trên Mac.

## Sử dụng

1. Chọn **Save Profile** muốn chơi trong game và lưu run solo, rồi về menu chính. Nếu **Save & Quit** đã đóng game, mở lại và đợi menu chính hiện ra trước khi dùng trainer. Game có thể chép bản Steam Cloud đè lên file local lúc khởi động.
2. Giữ game mở ở menu chính và chạy các lệnh sau trong thư mục dự án. Số `999` là ví dụ, hãy thay bằng số gold muốn đặt.

   ```sh
   ./trainer
   ./trainer 999
   ```

3. Trong game, mở màn hình **Save Profile** và chọn tạm một slot khác. Khi menu chính hiện ra, mở màn hình **Save Profile** một lần nữa và chọn lại slot mà trainer vừa in. Lúc này bấm **Continue**.

Menu chính đọc run khi được dựng. Đổi sang slot khác rồi quay lại sẽ dựng lại menu và đọc số gold mới từ file.

Trainer đọc lựa chọn profile của game mỗi lần chạy và in số slot. Nếu slot đó chưa có run đang lưu, lệnh báo lỗi.

Trainer lưu bản gốc cạnh file save của game dưới tên `current_run.save.trainer-backup-*`. Muốn khôi phục, quay về menu chính, chép bản sao về tên `current_run.save`, rồi đổi slot và quay lại như bước 3.

Để chỉnh riêng một file, chẳng hạn bản sao dùng để thử, chỉ định đường dẫn:

```sh
./trainer -save "/đường/dẫn/tới/current_run.save" 999
```

## Build

Với Go 1.26 trở lên:

```sh
go build -o trainer .
```
