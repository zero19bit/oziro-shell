# Harekat Festival demonstration

## Stage setup

Start from the existing desktop with Niri 26.04, Quickshell 0.3.2, a graphical terminal desktop entry and `notify-send`. Use the nested session for the public demo. Rehearse on the presentation machine before the event. The [test report](TEST-REPORT.md) determines which steps are cleared for live demonstration.

| Time | Slide or live segment | What to show |
| --- | --- | --- |
| 0:00–0:45 | 1. Oziro and the problem | Introduce the University of Tabriz project. Open the nested Oziro desktop and show wallpaper, panel and dock. |
| 0:45–2:10 | 2. Daily use | Search for the graphical terminal, move through results with the keyboard, launch it with Enter and return via the dock. Open the calendar. Show workspace navigation on the validated output. |
| 2:10–3:35 | 3. Linux service integration | Open Control Center, Wi-Fi and Bluetooth. Show actual capability and connection labels. Explain audio and power provider boundaries. Keep radio and threshold changes out of the stage run until the target laptop tests pass. |
| 3:35–4:45 | 4. Personalization | Select Aurora in Theme Studio. Show the accent and wallpaper changing across the shell, then open the widget dashboard. |
| 4:45–5:55 | 5. Notifications and tools | Send one message from a terminal launched inside the private preview. Show the toast and history. Open System Monitor to show real CPU and RAM readings. |
| 5:55–7:25 | 6. Architecture and evidence | Use the architecture diagram. Explain event-driven Niri and service data, on-demand window loading and the scope of measured startup and idle memory. |
| 7:25–8:20 | 7. Engineering and follow-up | Explain the ASUS read-back and restore path using the diagram or documentation. Close the preview and return to the original desktop. |

In the terminal launched inside the preview:

```bash
notify-send -a Oziro 'Harekat Festival' 'The preview session received this message.'
```

Use the captured screenshots if the presentation display or nested compositor cannot be started. Use read-only values only where the provider is available. Replace an unverified interaction with the corresponding architecture slide. [Native rehearsal captures](screenshots/README.md)

## Short explanation for the judges

«اوزیرو پوستهٔ بومی Wayland برای لینوکس است. Niri پنجره‌ها و فضای کاری را مدیریت می‌کند و پوسته با Quickshell و QML رابط کاربر را می‌سازد. تغییر فوکوس و فضای کاری از طریق IPC به پنل و داک می‌رسد. NetworkManager، BlueZ و PipeWire وضعیت تجهیزات را در اختیار کنترل سنتر می‌گذارند. پنجره‌هایی مثل تنظیمات و پایش سیستم هنگام نیاز بارگذاری می‌شوند. در پیش‌نمایش، نشست و اعلان‌ها جدا هستند و تغییرات ظاهری موقت می‌مانند. قابلیت‌های اختصاصی ASUS هم با بررسی مجوز، خواندن وضعیت پس از اعمال و مسیر بازیابی ارائه می‌شوند.»
