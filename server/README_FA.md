# راه‌اندازی Divkub نسخه ۷

این راهنما برای Ubuntu یا Debian با systemd، پایتون ۳.۱۱ به بالا و Nginx روی دامنه‌ی game.lingonikacademy.ir است. اگر از پنل، Docker یا سرویس ابری دیگری استفاده می‌کنی، تنظیمات معادل انتهای فایل را ببین. سرور قبلی را تا پایان تست حفظ کن. نسخه‌های قبلی کلاینت با پروتکل ۷ سازگار نیستند.

## ۱. تهیه‌ی نسخه‌ی پشتیبان

مسیر دیتابیس فعال و سرویس را از تنظیمات واقعی سرور پیدا کن. از کد، تنظیمات وب‌سرور و دیتابیس بکاپ امن بگیر. برای SQLite از backup استفاده کن تا تغییرات WAL هم لحاظ شوند. این مثال را با مسیر واقعی به‌عنوان کاربر مجاز اجرا کن.

```bash
umask 077
DB=/actual/path/to/rps_online.db
test -f "$DB" && sqlite3 "$DB" ".backup '$HOME/divkub-before-v7.db'"
sqlite3 -readonly "$HOME/divkub-before-v7.db" 'PRAGMA integrity_check;' '.schema users' '.schema friendships' '.schema match_history'
```

خروجی بررسی سلامت باید ok باشد. نام ستون‌ها و ساختار را با init_db در main.py تطبیق بده. فایل شامل توکن ورود است. آن را داخل Git، پوشه عمومی وب یا چت قرار نده. اگر دیتابیس زنده متفاوت است، قبل از جابه‌جایی نیاز به تبدیل داده داری.

## ۲. اجرا فقط برای تست

فایل Divkub-Server-v7.zip را به سرور منتقل کن. از محل فایل و در یک مسیر جدید اجرا کن.

```bash
sudo apt-get install python3-venv unzip sqlite3
sudo mkdir -p /opt/divkub-v7
sudo unzip -n Divkub-Server-v7.zip -d /opt/divkub-v7
sudo chmod 755 /opt/divkub-v7 /opt/divkub-v7/server
sudo chmod 644 /opt/divkub-v7/server/{main.py,rules.json,requirements.txt,test_protocol.py,divkub@.service,nginx-test.conf,nginx-production.conf}
cd /opt/divkub-v7/server
sudo python3 -m venv ../venv
sudo ../venv/bin/python -m pip install -r requirements.txt httpx
../venv/bin/python -m unittest test_protocol
sudo install -m 644 divkub@.service /etc/systemd/system/
echo PORT=18071 | sudo tee /etc/divkub-test.env
sudo systemctl daemon-reload
sudo systemd-analyze verify divkub@test.service divkub@production.service
sudo systemctl enable --now divkub@test
curl -fsS http://127.0.0.1:18071/health
```

در بلوک HTTPS دامنه فقط خط زیر را اضافه کن. پورت‌های داخلی را به اینترنت باز نکن. دسترسی تست را در صورت امکان به IP تیم محدود کن.

```nginx
include /opt/divkub-v7/server/nginx-test.conf;
```

```bash
sudo nginx -t && sudo systemctl reload nginx
curl -fsS https://game.lingonikacademy.ir/test/health
```

پاسخ باید دارای ok=true و test=true و protocol_version=7 باشد. در صورت خطا لاگ را با sudo journalctl -u divkub@test -n 60 بررسی کن. در Nginx برای ورود و درخواست‌ها محدودیت نرخ متناسب با تعداد بازیکن بگذار. هدرهای ورود یا محتوای درخواست‌ها را لاگ نکن. در مسابقه هر کلاینت تقریباً پنج بار در ثانیه وضعیت را می‌خواند.

## ۳. خروجی Godot و تست پذیرش

در Godot 4.7 ادیتور، Android Test و Windows Desktop Test به /test وصل می‌شوند. ویژگی divkub_test حتی هنگام Export Release در پریست تست فعال است. شناسه اندروید تست ir.lingonikacademy.divkub.test است. در منوی قهرمانان با F9 سطح تست را تغییر بده، اسکیل را تجهیز کن و با دو حساب مستقل یک Normal و یک Rush انجام بده. مصرف ۵ انرژی، اجرای اسکیل، خروج حریف و ورود مجدد را بررسی کن. سطح تست از ذخیره محلی می‌آید. انرژی آنلاین را سرور تعیین می‌کند.

برای تست محلی متغیر DIVKUB_TEST_URL را روی آدرس پایه‌ی سرور تست بگذار. در حالت معمول از HTTPS استفاده کن. پریست‌های Android و Windows Desktop برای انتشارند. آن‌ها را با Export With Debug خاموش بساز. شناسه قبلی و کلید امضای انتشار را قبل از آپدیت فروشگاه بررسی کن. در ادیتور برای بررسی رفتار انتشار بدون اتصال به سرور واقعی می‌توان تست زیر را از ریشه پروژه اجرا کرد.

```bash
DIVKUB_RELEASE_PREVIEW=1 godot --headless --path . --script res://tests/environment_test.gd
```

## ۴. انتشار بعد از تست و بررسی داده‌ها

بازی‌های فعال را تمام کن و ثبت تغییرات در سرویس قبلی را متوقف کن. بکاپ نهایی مرحله اول را با نام تازه بگیر. در صورت وجود کاربران قبلی، قبل از دریافت ترافیک دیتابیس سازگار را وارد کن. برای سرور کاملاً جدید بخش انتقال داده را رد کن.

```bash
echo PORT=18070 | sudo tee /etc/divkub-production.env
sudo systemctl start divkub@production
curl -fsS http://127.0.0.1:18070/health
```

در این مرحله هنوز مسیر عمومی انتشار را عوض نکن. برای انتقال کاربران قبلی به دیتابیس خالی و سازگار، نام بکاپ نهایی را جایگزین کن. دستور زیر فقط برای اولین انتقال است. اگر دیتابیس مقصد قبلاً داده دارد، ادامه نده. سرویس systemd مالکیت مسیر داده را مدیریت می‌کند.

```bash
BACKUP="$HOME/divkub-final.db"
DEST=/var/lib/divkub-production/rps_online.db
sudo systemctl stop divkub@production
test -f "$BACKUP" && sudo test -f "$DEST" && [ "$(sudo sqlite3 -readonly "$DEST" 'SELECT count(*) FROM users;')" = "0" ] && sudo sqlite3 "$DEST" ".restore '$BACKUP'"
sudo sqlite3 -readonly "$DEST" 'PRAGMA integrity_check;' 'SELECT count(*) FROM users;'
```

تعداد کاربران مقصد باید با بکاپ یکسان باشد. نام کاربری، توکن و دوستان در ساختار سازگار حفظ می‌شوند. جدول profiles_v7 برای XP، طلا و انرژی جدید است. حساب بدون رکورد معتبر سرور از سطح ۱، طلای صفر و انرژی ۲۰ شروع می‌کند. فایل ذخیره‌ی قدیمی کلاینت دست‌نخورده می‌ماند. XP محلی یا تستی وارد سرور نمی‌شود. اگر قبلاً پیشرفت واقعی در سیستم دیگری ذخیره شده است، ابتدا آن را با نگاشت شناسه‌ی کاربر منتقل کن.

```bash
sudo systemctl enable --now divkub@production
curl -fsS http://127.0.0.1:18070/health
```

بعد از تأیید test=false و protocol_version=7 و آماده شدن نسخه جدید کلاینت، مسیرهای قبلی /api/ و /health را در همان بلوک HTTPS با خط زیر جایگزین کن. مسیر تست را جدا نگه دار.

```nginx
include /opt/divkub-v7/server/nginx-production.conf;
```

```bash
sudo nginx -t && sudo systemctl reload nginx
curl -fsS https://game.lingonikacademy.ir/health
curl -fsS https://game.lingonikacademy.ir/test/health
```

برای برگشت، ثبت مسابقه جدید را متوقف کن، داده‌های جدید را بکاپ بگیر، تنظیمات Nginx و سرویس قبلی و کلاینت سازگار را برگردان. بازی‌های در حال اجرا با ری‌استارت از بین می‌روند. پیشرفت ایجادشده پس از انتقال باید جداگانه تطبیق داده شود.

## تنظیمات پنل و محدودیت‌ها

دو سرویس مستقل، هرکدام یک replica و یک worker با ریشه server و فرمان زیر اجرا کن. مقدار PORT را پنل تعیین می‌کند.

```bash
python -m uvicorn main:app --host 0.0.0.0 --port "$PORT" --workers 1
```

- تست با DIVKUB_ENV=test و DIVKUB_DATA=/data/test روی فضای پایدار و حذف پیشوند /test در پراکسی.
- انتشار با DIVKUB_ENV=production و DIVKUB_DATA=/data/production روی فضای پایدار جداگانه.
- برای هر دو سرویس هدرهای X-RPS-Token و X-RPS-Session باید عبور کنند. مسیرهای API نباید کش شوند.
- اعتبارسنجی سطح، انتخاب اسکیل، نوبت، تکرار فرمان و ثبت پاداش روی سرور است. مانا و اثر واقعی کارت‌ها را دو کلاینت محاسبه می‌کنند. توافق دو کلاینت دستکاری‌شده می‌تواند نتیجه ساختگی ایجاد کند. برای رقابت دارای جایزه واقعی به شبیه‌سازی مستقل سرور نیاز است.
- قطع بیش از ۶۰ ثانیه یا خروج بازیکن مسابقه را بدون پاداش خاتمه می‌دهد. انرژی شروع مسابقه بازگردانده نمی‌شود. در Normal برد و باخت به‌ترتیب ۳۰ و ۱۰ طلا و XP دارند. در Rush فقط طلا و در تساوی هیچ پاداشی داده نمی‌شود.
