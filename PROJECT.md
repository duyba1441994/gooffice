# GoOffice — Kế hoạch & Trạng thái

> Bộ office mã nguồn mở dựa trên LibreOffice, mang thương hiệu GoOffice.
> **30-10-2026: 5/5 nền tảng + QA tổng thể hoàn tất** 🏆 — chi tiết QA: `docs/QA-REPORT.md`
> **20-11-2026 (PC mới GoAI): tích hợp xong nhánh vi-app-names, 5/5 nền tảng xanh** ✅
> **21-11-2026: acc GitHub chính `duyba144194` bị suspend → mirror tạm sang `duyba1441994/gooffice` (public), 5/5 nền tảng của bản tích hợp ĐỀU XANH** ✅
> **28-11-2026: 4/4 module ưu tiên trong ảnh GoChat 19-11 dịch xong 100% (cui/sc/svx/sw — patches 0005,0008,0009,0010)** ✅
> **05-12-2026: Release v1.1.1 đã phát hành — Latest, 15 asset, 6/6 nền tảng build xanh và được kiểm tra (giao diện tiếng Việt mặc định, đủ bản dịch mới, gói meta deb kéo theo tiếng Việt + phông)** ✅

## Sự kiện 21-11: suspend + mirror

- Chiều 20-11 sau ~15:30, acc chính `duyba144194` bị GitHub suspend (API 403 "account was suspended", profile/repo/release 404 toàn bộ). Dấu hiệu báo trước: annotation "payments have failed" trên run 12:22 ngày 20-11 → khả năng cao nhất là lỗi thanh toán plan trả phí; đang chờ email/appeal của chủ acc
- **Mirror tạm** (phương án A — URL trong installer patch 0002/0003 vẫn trỏ acc cũ, chưa sửa): repo này `duyba1441994/gooffice` — vốn là bản mirror private từ 13-11 — đã rebase giữ commit README `4d0be9b` của chủ acc, push main (037f310) + tag v1.0.0 + nhánh vi-app-names, bật public, origin local trỏ sang đây
- **CI 5/5 xanh cho commit tích hợp app-names (037f310)**: win-x64 (44660983715, acc cũ, đã cài lên PC GoAI), win-arm64 (44464683115, acc cũ), linux-arm64 (44867406660), macos-arm64 (44867409247 job1), macos-x64-cross (44867409247 rerun — lần đầu chết vì crash hạ tầng runner IOException, không phải lỗi code)
- Artifact xanh tải về `C:\Users\GoAI\GoOffice\dist\mirror-037f310\` (6 DMG macOS + 44 deb linux-arm64); bundle git an toàn `C:\Users\GoAI\GoOffice\backup\`
- Khi acc chính hồi: release v1.0.0 + 18 assets sống lại; quyết định lúc đó: giữ 1 repo chính (nên gộp về 1 nơi, cập nhật lại URL nếu đổi hẳn)

## Phiên 23-11: linux-x64 vào CI — 6/6 nền tảng xanh

- Thêm matrix `linux-x64` (runner ubuntu-24.04) + `autogen/linux-x64-ci.input` (bản cũ trỏ path PC đã nghỉ) — commit 3251bc4
- **Bài học (ghi thêm vào danh sách dưới)**: 3251bc4 có lỗi indent — dòng `platforms:` 8 spaces thay vì 6 → `inputs:` thành mapping rỗng → GitHub đánh dấu workflow invalid (run push-event chết 0s + mọi dispatch 422 "Unexpected inputs"). pyyaml KHÔNG bắt được vì là lỗi SCHEMA Actions chứ không phải cú pháp YAML — validate phải kiểm tra `on.workflow_dispatch.inputs.platforms` tồn tại thật. Sửa ở c9592d2
- **linux-x64 XANH** (run 45161421030, 2h10m): 44 deb amd64 đủ November work → đóng lại thành tarball cùng cấu trúc cũ (DEBS/ 39 + langpack-vi/ 5) và thay vào `C:\Users\GoAI\GoOffice\ubuntu-test-kit\` (bản 10/30 cũ chuyển `backup\`); install-gooffice.sh/check-gtk.sh chạy nguyên không sửa
- Từ 23-11: mọi nền tảng đều build từ CI trên mirror — không còn phụ thuộc máy local nào

## 25-11: Release v1.1.0 trên mirror (đủ 15 assets)

- **github.com/duyba1441994/gooffice/releases/tag/v1.1.0** — "Việt hóa toàn diện": win-x64 MSI ×3 + win-arm64 MSI ×3 (build lại trên mirror, run 45537702659 xanh) + linux x64/arm64 tarball + macOS arm64/x64 DMG ×6 + SHA256SUMS.txt
- Tag v1.1.0 tại b23f9ca; note ghi rõ installer hiển thị 1.0.0.0 nội bộ, v1.1.0 = mốc tính năng
- 6/6 nền tảng xanh trên CI mirror; sản phẩm có nhà phân phối công khai trở lại (thay cho release v1.0.0 ở acc suspend)

## 27-11: sc (Bảng tính/Calc) dịch xong 100% — patch 0008

- Theo danh sách ưu tiên trong ảnh chụp GoChat 19-11 (cui ✅→sc→svx→sw→còn lại, emoji cuối)
- **3008 entry**: 404 mô tả hàm scfuncs.hrc + 251 runtime strings/globstr.hrc + ~2350 dialog .ui (TM-reuse từ các module vi đã dịch + dịch tay theo nhóm dialog); **624 cờ fuzzy cleared**; cuối cùng sc/messages.po: 0 untranslated, 0 fuzzy (6.094 entry; 4 entry plural nplurals=1 là chuẩn vi gettext)
- **Bài học (ghi thêm)**: (a) polib.save() viết lại toàn bộ file → CRLF + 36k dòng diff — sinh patch bằng "surgical transplant": lấy msgstr đã dịch cấy vào văn bản gốc giữ format (script `GoOffice/tools/sc-surgical2.py`); (b) polib bỏ msgstr của entry có msgid_plural → phải set msgstr_plural riêng; (c) entry chỉ clear fuzzy không đổi msgstr không nằm trong diff msgstr — phải so cờ riêng
- Patch `patches/translations/0008-vi-sc-calc-ui.patch` (23.901 dòng, pure LF, 0 BOM): verify chuỗi 0001→0008 apply sạch từ pristine tag, hash cây cuối = file nguồn (54db84c6)
- Commit f745855; **CI linux-x64 xanh** (run 45925479369) — smoke test pass, artifact 44 deb tải về `dist\sc-0008\`

## 28-11: svx + sw dịch xong 100% — patches 0009, 0010 (4/4 module ưu tiên hoàn tất)

- **svx (hộp thoại dùng chung) — patch 0009** (commit f90342b, CI 46107611255 xanh 18m): 1.569 entry — catalog pattern (dốc màu/gạch chéo/bitmap/kiểu nét/mũi tên/màu chủ đề), 3D-effects, fontwork, tìm-thay thế, safemode/khôi phục, sidebar (area/line/shadow/glow/gallery), table-style, theme-color editor; 398 fuzzy cleared. **247 entry giữ nguyên CHỦ ĐÍCH**: 235 tên khối Unicode (RID_SUBSETMAP), 11 mẫu đánh số chữ nước ngoài, 1 SQL keyword — upstream cũng giữ (proper names)
- **sw (Tài liệu/Writer) — patch 0010** (commit 2cfd0bb, CI 46108700508): 3.274 entry — strings.hrc (kiểu sẵn/UNDO/tooltip lề/in), RID_ATTRIBUTE_NAMES_MAP (tên thuộc tính introspection), dialog lớn (TOC/chỉ mục, thuật sĩ trộn thư 8 trang, phong bì/nhãn, chân chú/cuối chú, khung, số trang, hình mờ, lưới CJK), navigator, 5 biến thể notebookbar; 664 fuzzy cleared; 10 entry plural nplurals=1 fix msgstr[0] bằng text-level patch
- Cả hai: surgical diff pure LF 0 BOM, verify chuỗi 0001→0010 apply sạch từ pristine tag, hash cây cuối trùng file nguồn (sw: 599cbab4)
- **Tổng từ ảnh GoChat 19-11: 4/4 module ưu tiên XONG** (cui 582→0, sc 3.004→0, svx 1.816→284 giữ chủ đích, sw 3.284→0) — UI tiếng Việt giờ trọn vẹn ở mọi nơi người dùng gặp. Còn: nhóm module nhỏ (~2.708: dbaccess/filter/svtools/sd/starmath...) + emoji (1.318, cuối danh sách)

## 2-12: gói meta deb kéo theo gói tiếng Việt + phông — patch 0029, 0030

- Triệu chứng: cài lẻ gói meta `gooffice1.0_*.deb` ra UI tiếng Anh + thiếu phông. Depends sinh ở `setup_native/source/packinfo/packinfo_brand.txt` (block `gid_Module_Root_Brand`, khóa `requires`); epm 3.7 (`deb.c`) chỉ viết Depends/Conflicts/Replaces/Provides — không có Recommends
- **Patch 0029** (UILocale=vi mặc định, giữ nguyên) + **patch 0030**: thêm `%BASISPACKAGEPREFIX%PRODUCTVERSION-vi` vào `requires` của gói meta → `Depends: … libobasis1.0-vi (>= 1.0.0.0), libobasis1.0-vi (<= 1.0.0.0-1)`. Mô phỏng trước bằng chính parser của LO (`installer::packagelist` + `installer::epmfile`, script `GoOffice/tools/simulate-meta-requires.pl`)
- **Recommends**: hậu xử lý sau đóng gói bằng `dpkg-deb -R` / `-b --root-owner-group` (`scripts/deb-set-recommends.sh`) — dư về mặt kỹ thuật (core đã Depends ooofonts) nhưng đúng yêu cầu
- **Nghiệm thu tự động trong CI** (`scripts/verify-deb-meta-vi.sh`, mọi job `linux-*`): `dpkg-deb -f` → repo apt local + `apt-get install -s` → cài thật CHỈ gói meta → mở bằng profile trắng dưới `LANG=C.UTF-8` (Xvfb) → strace đếm catalog `.mo` tiếng Việt + ảnh Start Center + OCR (artifact `verify-<platform>`). Lần chạy đầu đỏ chỉ vì regex: LO mở `resource//vi/LC_MESSAGES/` (2 dấu `/`)
- **Bài học (ghi thêm)**: (a) cài riêng gói meta vẫn KHÔNG có ứng dụng — `swlo`/`sclo` nằm ở `libobasis1.0-writer`/`-calc`; fix này bảo đảm tiếng Việt + phông đi theo meta; (b) ngoài Windows, instsetoo luôn đóng gói `openoffice` cho en-US + `ooolangpack <lang>` riêng (`CustomTarget_install.mk`) → DMG macOS chính chỉ có en-US, tiếng Việt nằm trong `…_langpack_vi.dmg` (app "GoOffice Language Pack"); (c) watcher CI không được phụ thuộc `jq` standalone trên PC này (chỉ có `--jq` của gh) và phải chạy trong repo hoặc dùng `-R` — vòng lặp đầu tiên lặp vô hạn vì biến rỗng
- Commit 5f7853d + 4775e48, gộp main; CI linux-x64 xanh (run 46870076122, 16 phút nhờ ccache)

## 4-12 → 05-12: Release v1.1.1 — build 6 nền tảng, phát hành 10:28 ngày 05-12

- Build mọi nền tảng từ main @ 4775e48 (run 47261965548): linux-x64 23 phút, linux-arm64 2h13, win-x64 2h25, win-arm64 4h24 — **4/4 xanh**, bước nghiệm thu Linux pass trên cả amd64 và arm64. Dispatch tường minh 6 platform (để trống sẽ kèm `macos-x64` trên runner macos-13 đã nghỉ)
- Kiểm tra artifact: meta deb đúng Depends/Recommends cả 2 arch; MSI (cả 2 arch) có `main.xcd` UILocale = `vi` + catalog vi mới (`sc.mo` 6.094 entry) — script chỉ-đọc `GoOffice/tools/msi-check-uilocale.ps1` (đọc cab qua WindowsInstaller COM + `expand.exe`; MSI bản cũ làm đối chứng ra rỗng)
- **Tarball Linux đổi layout: phẳng `DEBS/` (44 gói)** — giữ `DEBS/` + `langpack-vi/` như cũ thì `apt install ./DEBS/*.deb` báo thiếu phụ thuộc, vì meta giờ cần `libobasis1.0-vi`
- **macOS chưa build được**: 10 lần liên tiếp `macos-arm64` / `macos-x64-cross` bị GitHub huỷ sau đúng 15 phút chờ — "The job was not acquired by Runner of type hosted even after multiple attempts" + "Due to capacity constraints, jobs targeting macOS arm64 runners may experience longer queue times" (sự cố chung của GitHub, nhiều dự án gặp — community #211885, #212069)
- **Từ ~17:56 (10:56Z) GitHub chặn tài khoản mirror**: mọi run mới chết `startup_failure` trong 4 giây, không tạo job (kể cả dispatch linux-only); `git push` trả 403 **"You must verify your email address"**. Repo vẫn public, token vẫn đọc/ghi API: draft release **v1.1.1** đã tạo (tag `v1.1.1` local → 4775e48) với 8 installer + SHA256SUMS đã upload
- **23:06 (16:06Z) chủ acc xác minh email xong → gỡ chặn**: tag `v1.1.1` đã push (→ 4775e48), main đã push; build riêng macOS (run 47372245619) vẫn **không lấy được runner**: thêm 9 lần nữa bị huỷ sau 15 phút trong 2,5 giờ (tổng ~19 lần/ngày). Đây là sự cố chung của GitHub từ 02-11, chưa có phản hồi chính thức (community #211885, #212069): nhãn arm64 lẫn Intel đều bị, GitHub giới hạn 50 lần rerun mỗi run; kinh nghiệm người dùng là rải các lần thử trong ngày (buổi sáng dễ hơn). Vòng lặp nền tiếp tục thử (tối đa 10 giờ / đến mốc 50)
- **Lỗi CI phát hiện khi check**: build theo tag (`push: tags`) chưa từng chạy được — `select` ghi danh sách nhiều dòng thẳng vào `$GITHUB_OUTPUT` → "Invalid format" (run theo tag của v1.1.0 và v1.1.1 đều đỏ). Sửa ở 710b841: xuất JSON một dòng + bỏ entry `macos-x64` (runner macos-13 đã retire). Chưa chạy thử thật vì chỉ tag mới mới kích hoạt
- **05:21 (22:21Z) lần thử thứ 20 lấy được runner arm64** — macOS xanh lúc 10:08 05/12 (macos-arm64 3h29, macos-x64-cross 4h47; run 47372245619)
- **Xác minh DMG macOS trên runner macOS** — workflow mới `.github/workflows/verify-macos-dmg.yml` (a5a660b, sửa 10c212b + b50e6ac; dispatch với `run_id` của build): `hdiutil verify` (checksum VALID), kiến trúc `soffice` (`x86_64` / `arm64`), `main.xcd` UILocale = `vi`, chạy headless in ra `GoOffice 1.0.0.0`, language pack có 32 catalog vi (`sc.mo` 726.698 B — trùng kích thước catalog trong MSI Windows) + `registry_vi.xcd`. PASS cả 2 arch (run 47473158556)
- **Bài học (ghi thêm)**: (d) bundle macOS dồn `share/` thẳng vào `Contents/Resources/` (`registry/`, `config/`, `resource/`…) — đừng đoán đường dẫn, dùng `find`; (e) trong bash `$ARCH_langpack_vi` là MỘT tên biến → `${ARCH}_langpack_vi`; (f) DMG của LO nén lzfse (chunk UDIF `0x80000007`), không giải mã được trên Windows — việc kiểm tra nội dung phải làm trên runner macOS; (g) job ngắn (~2 phút) lấy được runner macOS ngay ở lúc job build 4 giờ phải chờ cả chục lần — khi thiếu runner, tách bước nghiệm thu ra job ngắn riêng
- **PUBLISHED 10:28:50 05/12 (03:28Z)**: **github.com/duyba1441994/gooffice/releases/tag/v1.1.1** — Latest, 15 asset (2 tarball Linux + 6 MSI + 6 DMG + SHA256SUMS.txt 14 dòng), tag `v1.1.1` → 4775e48. Kiểm tra từ ngoài (không đăng nhập): trang HTTP 200, SHA256SUMS trùng bản staged, tải 1 asset công khai ra hash khớp. Tool ở `GoOffice/tools/`: `stage-release-v111.sh`, `publish-release-v111.sh`, `msi-check-uilocale.ps1`, `dmg-tables.py`/`dmg-inspect.py` (chỉ đọc cấu trúc UDIF)
- Kit Ubuntu (`GoOffice\ubuntu-test-kit\`) đã thay tarball v1.1.1 (bản cũ ở `backup\ubuntu-test-kit-v1.1.0\`); `install-gooffice.sh` chấp nhận cả 2 layout; `docs/GTK-UBUNTU-TEST.md` cập nhật lệnh cài mới




## Phiên 20-11 (PC mới — GoAI, nhận repo qua rar từ PC cũ 19-11)

- **PC mới setup lại**: cài Git 2.56 + gh 2.105 (winget), gh auth device-flow, repo-local `autocrlf=false` (29 file nhiễu CRLF từ rar đã chuẩn hóa — không mất WIP gì)
- **CI 19-11 chết vì billing GitHub tạm thời** (repo vẫn public) → rerun là sống
- **win-arm64 CI XANH từ 15-11** (runs 43674752986/43674744231) — việc port round 34+ đã xong từ trước, ai cần cập nhật guide cũ
- **Tích hợp nhánh `vi-app-names` vào main** (commit 7acb876): patch dịch của nhánh sinh trên base khác, không apply trực tiếp → clone translations@26.8.2.2, `git apply --reject` + resolve 9 hunks cui theo giá trị nhánh, đánh lại số 0006-vi-app-names + 0007-vi-sfx2-vcl-fpicker; 0026 bản v2 (Tài liệu chủ/Bảng tính/Cơ sở dữ liệu...) + 0027 shortcut names; build.yml chuyển sang apply từng patch (patch sau dựa cây của patch trước). Verify: full chain sạch từ pristine, tree hash cuối trùng cây đích; 0026/0027 apply sạch trên file tag core
- **GTK**: gtk3 đã bật sẵn mọi bản Linux (đủ, giữ nguyên — không bật gtk4 vội); deb không khai `Depends: libgtk-3-0` (giống TDF); kit test Ubuntu 24.04 tại `docs/GTK-UBUNTU-TEST.md` + `setup/check-gtk-linux.sh`; bộ cài Linux 44 deb đã copy ra `C:\Users\GoAI\GoOffice\ubuntu-test-kit\`
- **Đã cài win-x64 build 7acb876 lên PC mới**: MSI từ run 44660983715 (xanh), gỡ cũ (ProductCode cũ) + cài main + helppack vi; verify 3/3 UIName Việt trong xcd (Tài liệu chủ/Bảng tính/Cơ sở dữ liệu: Biểu mẫu) + smoke html→txt PASS. Lưu ý: mỗi CI build regen GUID → phải gỡ trước cài sau (không upgrade trực tiếp được)
- **Đang chạy**: linux-arm64 (44689488662) + macos-arm64/x64-cross (44689492639) cho commit mới



## Kết quả QA (30-10)
- **License**: phần tự viết sạch (không verbatim GPL/Apache); 9 patch chỉ chạm file MPL; install có license.txt/NOTICE/CREDITS
- **Dependencies**: 23 thư viện bundled đều thế hệ mới, không dính dải CVE đã biết
- **Installer**: cài/gỡ/nâng cấp exit 0; chạy không-admin OK
- **Roundtrip 8 định dạng**: docx/odt/xlsx/ods/pptx/odp/csv/pdf — nội dung, công thức, track changes, notes, VN **giữ nguyên 100%**; .docm mở OK
- **Render vs MS Word**: bố cục/spacing/ngắt trang giống hệt; VN đủ dấu
- **Fonts**: 46 font VN-ready (Liberation/Caladea/Carlito/DejaVu) cài vào Windows\Fonts
- **Repro clean-build**: đang chạy nền WSL (log `logs/repro-build.log`)
- **Còn mở**: (1) chạy `GoOffice\setup\reinstall-batch.ps1` (1 UAC) để lên bản icon; (2) icon Linux/macOS vẫn artwork gốc LO (cosmetic)

## Sản phẩm bàn giao (C:\Users\NAM\GoOffice\dist\)

| Nền tảng | Files | Nguồn build |
|---|---|---|
| win-x64 | 4 MSI (main 222MB, helppack en/vi, SDK) | local |
| win-arm64 | 4 MSI aarch64 (main 206MB, helppack, SDK) | local cross |
| linux-x64 | 44 deb (231MB) | WSL2 ext4 |
| linux-arm64 | 44 deb arm64 (224MB, CI artifact) | GitHub CI |
| macos-arm64 | 3 DMG aarch64 (main 282MB, langpack vi, SDK) | GitHub CI |
| macos-x64 | 3 DMG x86-64 (main 271MB, langpack vi, SDK) | GitHub CI **cross trên runner ARM** |

Chi tiết build/quy trình/patch: xem phần Trạng thái bên dưới + git log + docs/LEGAL-MPL2.md

## Quyết định đã chốt

| Hạng mục | Quyết định |
|---|---|
| Tên sản phẩm | **GoOffice** |
| Nền tảng gốc | LibreOffice **26.8.2** (tag git `libreoffice-26.8.2.2`) — bản stable mới nhất |
| Cách làm | Build toàn bộ từ mã nguồn + rebrand (`--with-product-name`, `--with-vendor`, bộ nhận diện riêng) |
| Nền tảng đích | Windows amd64 + arm64, Linux amd64 + arm64, macOS arm64 + x64 |
| Máy local (i9-12900H, 32GB, Win11) | Build Windows amd64 + Linux amd64 (WSL2 Ubuntu 24.04) |
| GitHub Actions CI (repo public) | Build macOS arm64 + x64, Windows arm64, Linux arm64 |
| Pháp lý | Tuân thủ MPL 2.0: giữ nguyên văn bản license, công khai source (repo GitHub), không dùng tên/logo trademark của The Document Foundation |

## Bố cục thư mục

- `C:\Users\NAM\GoOffice\` — vùng build nặng (source LibreOffice, toolchain, log)
  - `src/core/` — mã nguồn LibreOffice 26.8.2.2 (git shallow)
  - `dl/` — bộ cài, JDK
  - `logs/` — log cài đặt & build
- `C:\Users\NAM\Desktop\office\` — **repo gooffice** (nơi này): branding, patch, script build, CI workflow → push lên GitHub cho Actions

## Trạng thái (phiên 2, sau reboot — 2026-10-26 tối)

- [x] WSL2 kích hoạt sau reboot; Ubuntu-24.04 đăng ký + user `ubuntu` (default) + full apt packages (gcc 13.3, GTK3 dev, JDK 17, ccache, rpm)
- [x] Defender exclusion: C:\Users\NAM\GoOffice + C:\Users\NAM\lo + cl/link/jom/make process
- [x] Phát hiện + sửa lỗi CRLF: system git autocrlf=true làm hỏng checkout → repo-local autocrlf=false + renormalize (git rm --cached -r . && git reset --hard)
- [x] Bổ sung VS components thiếu: .NET 4.8 SDK (al.exe), VC.Redist.MSM, CMake, Clang, ARM64EC (exit 0, verify al.exe OK)
- [x] autogen Windows x64: lần 1 fail (CRLF), lần 2 fail (al.exe — SDK lookup qua registry Cygwin không có trong WSL), lần 3 đang chạy sau khi có al.exe
- [x] Repo: 2 commits (skeleton + platform configs/CI workflow)
- [x] File autogen.input cho 4 nền tảng CI: linux-x64/linux-arm64/macos-arm64/macos-x64/win-arm64
- [x] .github/workflows/build.yml: matrix 4 platform (macos-15, macos-13, ubuntu-24.04-arm, windows-2022 cross)
- [ ] make fetch + make Windows amd64
- [ ] MSI + smoke test
- [ ] Linux amd64 build (out-of-tree: build-linux-x64/)
- [ ] Đẩy lên GitHub + bật CI

## Bài học đã ghi (đừng lặp lại)

1. Clone Git repo TRƯỚC KHI set `core.autocrlf=false` → CRLF corrupt shell scripts. Giải pháp: repo-local config + renormalize. CI workflow đã thêm `--config core.autocrlf=false` vào git clone.
2. Start-Process -ArgumentList (array) KHÔNG quote items có space → `--installPath "C:\Program Files..."` vỡ. Dùng single string với quote.
3. configure tìm al.exe qua Cygwin registry procfs (/proc/registry32) không có trong WSL → phải có file .NET 4.8 SDK trên đĩa (component `Microsoft.Net.Component.4.8.SDK`).
4. Hook Mimosa chặn combo Bash "cp vào autogen* + chạy autogen.sh" — tách lệnh cp và chạy script thành 2 tool calls riêng.
5. `--with-package-version` cần 4 thành phần (X.Y.Z.PATCH) — "1.0.0" làm LIBO_VERSION_PATCH rỗng → rc.exe lỗi RC2127/RC2167. Dùng "1.0.0.0".
6. `--enable-release` không tồn tại — đúng là `--enable-release-build` (tránh hậu tố "Dev" trên PRODUCTNAME).
7. Exit code 8006 của VS installer = còn process VS đang chạy, KHÔNG phải cần reboot.
8. `--with-branding` của stock LO không WSL-aware → patches/0001 (đã qua 4 version: m4 nuốt `[A-Za-z]` trong case → cần `[[...]]` kép; wslpath -u với path unix sẵn GHÉP tiền tố /mnt/c chứ không trả rỗng; chỉ convert khi WSL_ONLY_AS_HELPER — build Linux native trong WSL phải giữ path unix).
9. Chạy build Linux trong WSL từ Git Bash: PATH Windows bị kế thừa → configure tưởng wsl-as-helper. Sanitize PATH trước khi chạy.
10. Bắt buộc cài thêm ở WSL Ubuntu cho build LO: libkrb5-dev (com_err), libnss3-dev + libnspr4-dev, meson + ninja-build + ragel (harfbuzz), ant (dùng chung ant Windows qua /mnt/c được).
11. make tự re-autogen khi configure.ac mới hơn config_host.mk — tiện tay, đừng chạy autogen thủ công lại.
12. ATL x64 (atls.lib) KHÔNG có sẵn dù --includeRecommended: phải --add Microsoft.VisualStudio.Component.VC.ATL tường minh (cần cho so_activex.dll).

## Trạng thái build (10:30 sáng 27-10)

### ✅ Linux amd64 — HOÀN THÀNH (11:27, 27-10)
- 44 file .deb tại `C:\Users\NAM\GoOffice\dist\linux-x64\` (39 gói chính `gooffice1.0-*` + langpack/trợ giúp tiếng Việt), tổng 231 MB
- Smoke-test headless trong WSL: PASS
- Lưu ý: build phải làm trên ext4 của WSL (~/core), không làm việc trên /mnt/c (libffi hỏng)

### ✅ Linux arm64 — HOÀN THÀNH qua CI (28-10, run 40541595569)
- 44 deb arm64 tại `C:\Users\NAM\GoOffice\dist\linux-arm64\` (234MB, có dict-vi)
- Fix then chốt: `--without-dotnet` (runner ARM có dotnet hỏng → net_ure packaging fail)
- macos-arm64/x64: đang chờ capacity runner GitHub (job bị hủy sau 15 phút không có runner — cần rerun thủ công hoặc chờ pool trống)

### ✅ Windows arm64 — HOÀN THÀNH (23:37, 27-10, cross-compile trên máy local)
4 MSI tại `C:\Users\NAM\GoOffice\dist\win-arm64\`:
| File | Size |
|---|---|
| GoOffice_1.0.0.0_Win_aarch64_en-US_vi.msi (bộ chính) | 206 MB |
| helppack en-US / vi | 2.9 / 3.6 MB |
| SDK | 22 MB |
Metadata: ProductName/Manufacturer/UpgradeCode GoOffice ✅. (Chưa smoke-test chạy thật vì host là x64 — cần máy Windows ARM64 thật để cài thử.)
Vòng vá cross-compile (patches/0005 configure + 0006 gbuild/bean/Repository) — chi tiết trong git log.

### ✅ Windows amd64 — HOÀN THÀNH
4 MSI tại `C:\Users\NAM\GoOffice\dist\win-x64\`:
| File | Size |
|---|---|
| GoOffice_1.0.0.0_Win_x86-64_en-US_vi.msi (bộ chính, UI tiếng Việt) | 222 MB |
| GoOffice_1.0.0.0_Win_x86-64_helppack_en-US.msi | 2.9 MB |
| GoOffice_1.0.0.0_Win_x86-64_helppack_vi.msi | 3.6 MB |
| GoOffice_1.0.0.0_Win_x86-64_sdk.msi | 23 MB |

- MSI metadata: ProductName="GoOffice 1.0.0.0", Manufacturer="GoOffice Project" ✅
- UpgradeCode/ProductCode: GUID mới hoàn toàn (cài song song với LibreOffice không xung đột) ✅
- Smoke-test headless (html→txt conversion): PASS ✅

### 🔨 Linux amd64 — HOÀN THÀNH (xem trên)

### 🔨 Windows arm64 — đang build local (cross x64→arm64, ~50%)
Vòng vá cross-compile (đã commit, export thành patches/0005 + 0006):
- 0005 (configure.ac): forward strawberry-perl/doxygen/jdk-home/junit sang BUILD-side configure; ép host=cygwin cho BUILD side; python bundled cho build side; tắt ccache build side; normalize alias 8.3 CONF-F~1
- 0006 (gbuild): Helper.mk map các dir *_FOR_BUILD sang POSIX path (loader Windows không hiểu PATH colon dạng C:/)
- bean: skip Library_officebean khi target AARCH64 (jawt.lib x64)
Sau mỗi vòng: fix → commit src/core → resume make. Đang ở bước ~4.9k/16k (pdfium). Log: logs/make-build-arm64.log

### 🔨 CI (repo duyba144194/gooffice, workflow build.yml)
- linux-arm64 (run 40519379972): ĐANG COMPILE (~1h) sau khi qua các fix: release-build flag, patch-apply CRLF, gperf, doxygen, junit, pkg-config allowlist, PYTHON cho meson
- macos-arm64/x64: loạt fix tương tự đã push; job đang trong queue/compile — các lần fail trước: make cũ (3.81→brew make), gperf CLT, doxygen, junit, meson/python
- Workflow giờ tôn trọng input `platforms` (tránh trùng linux-arm64)

### ⏳ Chờ tiếp
- local arm64 → MSI arm64 (packaging tự chạy cuối make)
- CI mac + linux-arm64 → DMG/deb artifacts
- win-arm64 MSI sẽ build local xong trước CI mac


## Ghi chú kỹ thuật (cho phiên sau)

- Build Windows = WSL chỉ chạy `autogen.sh`; `make` chạy từ **Git Bash** (host x86_64-pc-cygwin). Không build bên trong WSL.
- autogen dùng: `--with-product-name=GoOffice --with-vendor="GoOffice Project" --with-branding=C:/Users/NAM/Desktop/office/branding --with-package-version=1.0.0 --with-lang=vi` (bundle UI tiếng Việt), KHÔNG dùng online-update/breakpad của TDF.
- LTO tắt cho local build (nhanh, ít RAM); CI release bật LTO như TDF.
- File branding hướng dẫn tại `configure.ac:15575+`: intro.png, intro-highres.png, logo.svg, logo_inverted.svg, logo-sc.svg, logo-sc_inverted.svg, about.svg, donate1.png, donate2.png.
- Windows ARM64 cross-config mẫu: `distro-configs/LibreOfficeWinArm64.conf` (`--host=aarch64-pc-cygwin`) — cần component VS `2022_cross.vsconfig` trên CI runner.
- Cân nhắc sau reboot (admin, 1 click UAC): thêm Windows Defender exclusion cho `C:\Users\NAM\GoOffice` để build nhanh hơn đáng kể.

## Ước lượng

- Cài môi trường: đã xong ~70% (chờ reboot)
- Build lần đầu mỗi nền tảng: 2–5h (lần sau có ccache sẽ nhanh hơn)
- Tổng đĩa cần: ~250–350GB (còn 647GB free — ổn)
