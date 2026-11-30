# Slay the Spire 2 Trainer cho macOS

Trainer SwiftUI cho Slay the Spire 2 trên macOS 14 trở lên, hỗ trợ bản Steam. Giao diện có tiếng Việt và tiếng Anh.

## Tính năng

- Chỉnh gold ngay trong run solo bằng nút **Áp dụng ngay**.
- Đặt mức năng lượng tối đa rồi bấm **Lưu**. Từ trận solo tiếp theo, năng lượng được nạp đầy mỗi lượt. Xoá ô nhập rồi lưu để dùng lại mặc định của game.
- Xoá nhiều thẻ ở cửa hàng và tự nâng thẻ lên cấp tối đa trong run solo.
- Cài, cài lại hoặc gỡ mod gameplay và bản dịch tiếng Việt ngay trong Trainer.

## Build từ mã nguồn

Cần Xcode Command Line Tools, .NET SDK 9 và Slay the Spire 2 đã cài qua Steam.

```sh
git clone https://github.com/tieutantan/Slay-the-Spire-2-Trainer-Mac.git
cd Slay-the-Spire-2-Trainer-Mac
./build-app.sh
```

Script tạo và mở `Slay the Spire 2 Trainer.app`. Nếu game nằm ngoài thư viện Steam mặc định, đặt `STS2_APP` trỏ đến `SlayTheSpire2.app` khi build hoặc chạy test.

## Cài và dùng mod

1. Mở **Cài đặt → Quản lý mod** trong Trainer và cài mod muốn dùng. Nếu Trainer chưa tìm thấy game, bấm **Chọn game…** và chọn `SlayTheSpire2.app`.
2. Thoát hẳn game nếu đang mở, sau đó mở lại và bật mod đã cài trong game.
3. Vào run solo để dùng các tính năng gameplay. Nếu đã cài bản dịch, chọn **Tiếng Việt** trong phần ngôn ngữ của game.

## Đóng góp

Báo lỗi qua [GitHub Issues](https://github.com/tieutantan/Slay-the-Spire-2-Trainer-Mac/issues) hoặc gửi pull request. Khi báo lỗi, ghi phiên bản macOS, phiên bản game và các bước tái hiện.

Chạy `./test.sh` trước khi gửi thay đổi mã. Dùng `./test.sh --app-only` nếu chỉ có Xcode Command Line Tools.

## Giấy phép

Kho mã hiện chưa có tệp giấy phép cho Trainer.
