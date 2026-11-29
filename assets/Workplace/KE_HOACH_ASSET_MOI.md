# Kế hoạch làm asset mới (chờ duyệt, CHƯA làm hình nào)

Ngày 2026-11-28, sau khi gộp main của Minh (916ae37). Cách tìm: quét id trong code (artifact, bottle, enemy, status/intent, ticket) rồi đối chiếu với file hình trong `assets/` (không tính `_Source`/`_Archive`).

## 1. Danh sách asset mới còn thiếu hình

| Loại | Số lượng | Hiện giờ game hiển thị gì |
|---|---|---|
| A. Icon artifact | 23 | emoji tạm |
| B. Mặt vé (Ticket) | 17 | vẽ bằng code (hình đa giác + emoji ở giữa) |
| C. Icon trạng thái Stunned | 1 (`status_stunned`) | thiếu icon |
| D. Việc cũ còn mở trong `docs/art_progress.md` | ~10 nhóm | chưa kiểm còn mở hay không |

Không cần làm: quái (93 quái, các tên "thiếu" là bản rig/biến thể/nhóm đã có hình: Pianist, Yin Yang, Rồng, Spiderling...), bình thuốc (đủ), chữ banner nhân (Septuple/Octuple đã có), SFX chuông/đồng hồ (đã có).

### A. 23 icon artifact (Puppet/Icon/Artifact/<id>.png)
- Token màu (4): red_token, blue_token, green_token, rainbow_token
- Tim (3): thorn_heart (gai), coal_heart (than), dark_heart (tối)
- Đồ ăn/đồ chơi (4): candy_apple, glow_stick, cactus_plushie, kunai
- Đồ nghề/đồ vật (7): scholar_quill (bút lông), carver (dao khắc), collector, shopping_list, magician_hat, leather_glove, bulwark (tấm chắn)
- Đặc biệt (5): golden_ticket, halo, monochrome_prism, switcheroo, cursed_book (legendary, nguyền)
(Scholar's Quill thuộc pool "none" vẫn nên có hình vì nhặt được trong run.)

### B. 17 mặt vé
health, marble, shield, greater_marble, duplication, timeout, wax, blessing, fixing, money, discount, carving, encore, rehearsal, upgrade, removal, mystery (pictogram giữa vé: tim, bi, khiên, nhiều bi, hai bản sao, đồng hồ cát, sáp, vòng hào quang, dụng cụ, xu, %, đục, mặt nạ, quay lại, sao lên, kéo, dấu hỏi).
Code đã hỗ trợ sẵn: hình tên `ticket_<id>.png` thay luôn cả tấm vé (tỉ lệ ngang:dọc 2.1:1).

### C. Icon `status_stunned`
Sao vàng quay vòng quanh đầu (code đang vẽ sao rời trên đầu quái, nhưng bảng trạng thái cần icon).

### D. Việc cũ (chưa kiểm còn mở không, cần anh xác nhận)
Nền Treasure Room + Screen Victory; rương mở/đóng; khung thẻ Treasure bị nguyền; icon Fuse (ngọn lửa, mắt, cảnh báo, mũi tên); xe hàng Merchant, nhãn giá, đồng xu Buy; icon phần thưởng sự kiện (Max HP, lá, artifact, spell, Legendary, Cursed, nhựa tím); tay chỉ + hộp Sprout trong hướng dẫn; huy hiệu Elite/Boss; icon Resin.

## 2. Phong cách theo từng loại (khớp game: rối gỗ Séc cổ, sơn sữa sờn mép)

Chung: nền HỒNG thuần #FF00FF (vật thể không có hồng); vật thể một mình, giữa ảnh, không đĩa/vòng/khung đỡ phía sau; không chữ; cắt nền bằng Tachnen; KHÔNG resize, chỉ trim viền.

- **A. Artifact**: dùng đúng `artifact_icons_style.txt` có sẵn (vật gỗ chạm tay, sơn sữa đỏ-nâu vàng-kem-xanh mòng két, chi tiết đồng/sắt cũ, nhìn vuông, đọc được ở 48 px). Mỗi artifact một vật thể đơn, góc nhìn thẳng. Token: 4 đồng xu/viên gỗ dẹt đúng màu đỏ/xanh dương/xanh lá/cầu vồng; Tim: cùng một khuôn tim gỗ, khác chất liệu (gai, than hồng, đen tím); Cursed Book: sách bìa gỗ có ổ khoá xích, viền tím ám.
- **B. Vé**: kiểu vé hội chợ xưa, bìa giấy cứng kem ngả vàng dán lên nền gỗ, mép răng cưa/khuyết tròn hai bên, chấm sơn tay đỏ cam; Common viền cam, Rare viền vàng (đúng màu code đang dùng); ở giữa chỉ một pictogram sơn tay (tim, khiên, đồng xu...). Không chữ (luật "vé không có chữ"). Gửi Gemini ở tỉ lệ 2.1:1 (dưới ngưỡng 21:9, không cần khung đệm). Lưu ý: các khuyết/răng cưa phải trong suốt sau khi cắt nền, nên nền đen phải rõ.
- **C. Icon trạng thái**: dùng `effect_icons_style.txt` (pictogram gỗ chạm nhìn thẳng, debuff nghiêng đỏ/tím/xám, đọc được ở 32 px). Stunned: ba ngôi sao vàng gỗ xoay quanh một vòng.
- **D. Việc cũ**: phong cách nền/icon phòng theo prompt sẵn có (`map_room_art_prompts.txt`, `treasure_art_prompts.txt`, `icons_style.txt`); làm sau A–C, và chỉ làm cái anh xác nhận còn mở.

## 3. Quy trình mỗi loại
1. Viết file prompt `Tên: mô tả` mỗi dòng (không tiêu đề), style để file riêng, kiểm bằng `store.parse_prompt_text`; đặt ở `assets/Workplace/<loại>/`.
2. ImageSet `--batch` (tài khoản chính) → ảnh thô.
3. Anh duyệt ở `Workplace/` (đây là chỗ chờ kiểm tra), tôi chỉ làm lại những cái anh gạch.
4. Cắt nền Tachnen giữ kích thước, trim viền; chép vào đúng thư mục game (`Icon/Artifact`, `UI/...`, `Icon/Effect`) theo tên `<id>.png`.
5. Kiểm trong game: chạy trận/shop/túi xem có hiện đúng chưa (artifact, vé trong thanh vé + ưu đãi vé, bảng trạng thái).

Thứ tự đề nghị: C (1 hình, thử quy trình) → A (23) → B (17, cần duyệt mẫu 2–3 vé trước khi làm hết) → D.

## 4. Cần anh quyết
1. Vé: làm hình vé thật (kiểu hội chợ như trên) hay giữ hình vẽ bằng code, chỉ đổi emoji ở giữa thành pictogram gỗ?
2. Nhóm D: những việc nào trong danh sách còn thật sự thiếu?
3. Gemini/ImageSet tốn hạn mức: đồng ý chạy lô A (23 hình) sau khi duyệt kế hoạch này không?

## 5. Chưa kiểm
Tôi chưa chạy game thật để xem từng chỗ hiện emoji; danh sách dựa trên việc đối chiếu tên trong code với file hình. Chưa kiểm sự kiện "?" mới của Minh có cần props mới không.
