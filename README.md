# Giao diện Mac cho Ubuntu

Biến một máy Ubuntu thành giao diện kiểu macOS (bản sáng) bằng một lệnh, kèm phím tắt kiểu Windows và bộ gõ tiếng Việt kiểu UniKey.

![Màn hình chính](docs/man-hinh.jpg)

## Cài

```bash
git clone https://github.com/leholongbat-Tech/giao-dien-mac.git
```

```bash
cd giao-dien-mac && ./install.sh
```

Đừng chạy bằng `sudo`; script tự hỏi mật khẩu khi cần. Cài xong hãy **khởi động lại máy**. Nếu vào máy mà chưa thấy giao diện Mac, chọn phiên **Xfce Session** ở màn hình đăng nhập.

Cập nhật máy đã cài: `git pull` rồi chạy lại `./install.sh`. Lần chạy lại sẽ đặt lại thanh trên và phím tắt theo repo này; các ứng dụng bạn đã ghim trên dock được giữ nguyên.

| Tùy chọn | Tác dụng |
|---|---|
| `--khong-phim-tat` | Giữ nguyên phím tắt hiện tại |
| `--khong-hinh-nen` | Không tải bộ hình nền 4K |
| `--khong-goi` | Không cài gói hệ thống, không cần sudo |
| `--khong-doi-phien` | Không đặt XFCE làm giao diện mặc định |
| `--dat-lai-dock` | Xếp lại dock như mặc định |
| `--khong-bo-goc` | Không dùng picom để bo tròn bốn góc cửa sổ |
| `--khong-bo-go` | Không cài và không chỉnh bộ gõ tiếng Việt |

## Có gì

- **Thanh trên** trong suốt, chữ tự đổi trắng/đen theo hình nền như macOS 26: menu quả táo, tên và menu của ứng dụng đang dùng, thông số CPU, RAM, GPU (card NVIDIA), mạng, tìm kiếm, đồng hồ. Menu thả xuống luôn nền sáng, không gạch chân chữ cái.
- **Dock** tự về đúng chỗ khi đổi độ phân giải và tự mở lại nếu bị sập. Dock chỉ ghim những ứng dụng có trên máy (trình duyệt, VS Code, Claude…).
- **Launchpad**, cửa sổ có nút đỏ vàng xanh và bo tròn cả bốn góc (nhờ picom), icon, con trỏ, font Inter.
- **11 hình nền 4K** tự đổi mỗi 5 phút.
- **Mission Center:** giám sát máy, giống Task Manager. Mở bằng `Ctrl+Shift+Esc`, dock, menu, Launchpad hoặc bấm vào thông số trên thanh trên thì nó vẽ bằng CPU thay vì card đồ họa (xem [Dùng qua Remote Desktop](#dùng-qua-remote-desktop)).
- **Bộ gõ tiếng Việt** ibus-bamboo, chỉnh giống UniKey.

![Launchpad](docs/launchpad.jpg)

## Phím tắt

| Phím | Tác dụng |
|---|---|
| `Win` | Menu tìm kiếm |
| `Win+S` / `Win+R` / `Win+E` / `Win+I` | Tìm ứng dụng / chạy lệnh / thư mục / cài đặt |
| `Win+1` … `Win+9` | Ứng dụng thứ 1–9 trên dock |
| `Win+mũi tên` | Xếp nửa trái, nửa phải, phóng to, thu nhỏ |
| `Win+D` / `Win+M` / `Win+Tab` | Hiện desktop / thu nhỏ tất cả / danh sách cửa sổ |
| `Win+Ctrl+←` `→` | Chuyển desktop ảo |
| `Win+V` / `Win+.` | Lịch sử clipboard / ký tự, emoji |
| `Win+Shift+S` | Chụp theo vùng vào clipboard |
| `Ctrl+Shift+Esc` | Mission Center |

## Gõ tiếng Việt

| Phím | Tác dụng |
|---|---|
| `Ctrl+Shift` (nhấn rồi thả) | Chuyển Việt / Anh; hoặc bấm nút **VI** / **EN** trên thanh trên |
| `w` `[` `]` | Ra ư, ơ, ư như Telex của UniKey; cần gõ dấu ngoặc vuông thì chuyển sang EN |
| `Ctrl+Shift+~` | Bảng chọn chế độ gõ của Bamboo, dùng khi một ứng dụng gõ bị lỗi |

- **Gõ VNI:** bấm icon **V**, chọn **Kiểu gõ → VNI**. Nếu máy đã dùng Bamboo với VNI từ trước thì bộ cài giữ nguyên.
- **Vào máy bằng Remote Desktop:** chuyển UniKey trên máy bạn đang ngồi sang tiếng Anh, nếu không chữ dễ bị lặp hoặc sai dấu.
- `ibus-bamboo` không có trong kho Ubuntu nên bộ cài thêm PPA `ppa:bamboo-engine/ibus-bamboo` của tác giả bộ gõ. Không muốn thì dùng `--khong-bo-go`.

## Còn khác Mac thật

- **Chrome:** muốn có nút đỏ vàng xanh, mở **Settings → Appearance → Theme** rồi chọn **Use GTK**. Việc này thay màu giao diện Chrome bạn đang chọn bằng màu của hệ thống.
- **VS Code:** vẫn dùng nút riêng. Đừng đặt `"window.titleBarStyle": "native"`: khi thử, menu trên thanh trên bị kẹt ở menu của VS Code dù đã chuyển sang ứng dụng khác.
- **Claude:** tự vẽ khung cửa sổ, không đổi được nút.
- **Dock không làm mờ nền phía sau:** picom làm mờ cả dải ngang màn hình chứ không riêng phần dock, nên không bật.
- **Chrome và Claude** tự vẽ khung nên góc dưới của chúng vẫn vuông.

## Dùng qua Remote Desktop

- **Tắt chuyển động:** khi cài trong một phiên Remote Desktop (xrdp), bộ cài tắt chuyển động của giao diện. Chrome đọc cài đặt này lúc mở và bỏ cuộn mượt, nên mỗi nấc lăn chuột chỉ vẽ lại 1 lần thay vì khoảng 10. Bộ cài chỉ đặt ở lần cài đầu; muốn bật lại thì chạy lệnh dưới rồi mở lại ứng dụng:

  ```bash
  xfconf-query -c xsettings -p /Gtk/EnableAnimations -s true
  ```

- **Mission Center vẽ bằng CPU:** bình thường nó vẽ bằng card đồ họa. Trên máy thử, khi card đang bận chạy mô hình AI, kênh vẽ bị hỏng và nó ghi lỗi vào log khoảng 500 dòng mỗi giây. Bộ cài tạo một tệp mở riêng ở `~/.local/share/applications` và cho dock ghim tệp đó. Sau khi cập nhật từ bản cũ, nếu Mission Center đang mở thì đóng rồi mở lại một lần, nếu không dock hiện hai icon. Mở bằng lệnh `mission-center` trong Terminal thì vẫn vẽ bằng card đồ họa và hiện thành icon riêng.
- **Gõ tiếng Việt từ iPad:** để bàn phím ảo của iPad ở **English (US)**, chạm nút **VI** / **EN** trên thanh trên để chuyển, rồi gõ Telex. Chữ bị tự sửa thì tắt **Auto-Correction** và **Predictive Text** trong cài đặt bàn phím của iPad.
- **Hiệu ứng vẫn bật:** trên máy thử, bo góc, bóng đổ và dock phóng to chỉ tốn vài phần trăm một lõi CPU qua Remote Desktop. Nếu mạng chậm, thu nhỏ cửa sổ Remote Desktop sẽ đỡ hơn tắt hiệu ứng.

## Khi có sự cố

- **Mất dock hoặc thanh trên:** `Win+S`, gõ `dock`, chọn **Hiện lại dock**. Mất icon **V/EN** cũng làm như vậy.
- **Màn hình giật hoặc hình vẽ lỗi** (máy yếu hoặc Remote Desktop), bỏ picom và quay về hiệu ứng của XFCE:

  ```bash
  ~/.local/bin/mac-ui-hieu-ung.sh tat
  ```

  Muốn bật lại thì thay `tat` bằng `bat`. Nếu vẫn giật, tắt hẳn hiệu ứng trong suốt:

  ```bash
  xfconf-query -c xfwm4 -p /general/use_compositing -s false
  ```

- **Có tệp `~/.local/bin/xfwm4`:** tệp này mở trình quản lý cửa sổ với `--compositor=off` khi picom đang chạy, nếu không `xfwm4` ghi cảnh báo liên tục vào log. Xóa đi vẫn vào máy bình thường, chỉ là cảnh báo có lại.

- **Gỡ, trả lại cấu hình cũ:**

  ```bash
  ./go-cai-dat.sh
  ```

  Cấu hình trước khi cài được lưu ở `~/.local/state/giao-dien-mac/goc`.

## Yêu cầu

Làm và thử trên Ubuntu 26.04 với XFCE 4.20. Bản Ubuntu/Debian khác có thể chạy được nhưng chưa thử. Không dùng cho Windows.

## Nguồn

Tải từ GitHub lúc cài, theo phiên bản cố định, đều của [vinceliuice](https://github.com/vinceliuice): WhiteSur-gtk-theme và WhiteSur-wallpapers (MIT), WhiteSur-icon-theme và WhiteSur-cursors (GPL-3.0). Bộ gõ: [ibus-bamboo](https://github.com/BambooEngine/ibus-bamboo) (GPL-3.0), cài từ PPA của tác giả. `files/plank/dock.theme` sửa từ WhiteSur-gtk-theme (MIT, © vinceliuice). Không liên kết với Apple.
