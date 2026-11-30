# Slay the Spire 2 Trainer cho macOS

Ứng dụng SwiftUI độc lập cho macOS 14 trở lên, dùng để chỉnh gold, năng lượng mỗi lượt và dịch vụ xoá thẻ trong run solo.

## Cài và gỡ mod

Mở **Cài đặt** bằng nút bánh răng ở đầu trainer. Trong **Ngôn ngữ trainer**, chọn **Tiếng Việt** (mặc định) hoặc **English**. Trong **Quản lý mod**, bạn có thể cài, cài lại hoặc gỡ từng mod đi kèm. Nếu Steam lưu game ở nơi khác, bấm **Chọn game…** và chọn `SlayTheSpire2.app`. Trainer ghi nhớ ngôn ngữ và vị trí game đã chọn.

Sau khi cài hoặc gỡ, thoát hẳn game rồi mở lại nếu game đang chạy. Lần đầu cài, bật mod tương ứng trong game. Để dùng bản dịch, chọn **Tiếng Việt** trong phần ngôn ngữ của game. Cài đặt của trainer được giữ lại khi gỡ mod.

## Chỉnh trực tiếp khi đang chơi

Vào run solo, nhập số gold trong trainer và bấm **Áp dụng ngay**. Game cập nhật gold trong bộ nhớ và ghi vào save theo cơ chế lưu của game. Công tắc xoá thẻ hoạt động độc lập với chỉnh gold.

Trong mục **Năng lượng mỗi lượt**, nhập số năng lượng muốn có rồi bấm **Lưu**. Từ trận solo tiếp theo, số đã lưu trở thành mức tối đa và được nạp đầy ở đầu mỗi lượt. Cài đặt được giữ khi đóng trainer. Để dùng lại năng lượng mặc định, xoá số đã nhập rồi bấm **Lưu**.

## Build từ mã nguồn

Cài Xcode Command Line Tools, .NET SDK 9 và game qua Steam. Nếu game ở thư viện Steam khác, đặt biến môi trường STS2_APP trỏ đến SlayTheSpire2.app khi build. Sau mỗi lần cập nhật dự án, chạy `./build-app.sh`. Khi build và kiểm tra chữ ký thành công, script chờ Trainer cũ thoát hẳn, thay bundle và tự mở bản mới. Nếu build lỗi, Trainer đang chạy vẫn mở.

## Chạy test

Chạy `./test.sh` để kiểm tra mã SwiftUI, chạy test cho live gold, năng lượng, công tắc thẻ và cài mod, rồi kiểm tra dữ liệu đầu vào và các điểm móc Harmony của mod. Bộ test mod dùng .NET SDK 9 và DLL của game đã cài. Dùng `STS2_APP` nếu game nằm ở thư viện Steam khác, hoặc `DOTNET` nếu `dotnet` nằm ngoài `PATH`.

Chạy `./test.sh --app-only` nếu chỉ có Xcode Command Line Tools. Test dùng file tạm và không khởi động game. Khi thêm hoặc sửa hành vi, cập nhật test tương ứng rồi chạy lại `./test.sh`.
