# VTOS Linux — дистрибутив из vtos_2_1.py

**База:** Debian 12 «bookworm» + live-build. Почему она: VTOS уже использует `apt/dpkg`, `systemd (timedatectl)`, NetworkManager (`nmcli`/`nmtui`), `ip`, `sudo`, а bookworm — последний Debian, который ещё выпускает ядро для **32-битных i386** ПК. Поэтому один и тот же код идёт и на новые машины, и на самые старые.

| Образ | Железо | Загрузка |
|---|---|---|
| `amd64` | любой 64-битный ПК/ноутбук/мини-ПК | BIOS + UEFI |
| `i386` (ядро 686) | старые 32-битные ПК (ориентировочно Pentium III/Athlon и новее) | BIOS |

Оценка ресурсов (не измерено, нужно проверить на вашем железе): ~512 МБ ОЗУ комфортно, ~256 МБ с натяжкой; ISO порядка 400–600 МБ из-за прошивок Wi-Fi/GPU.

## Сборка
Нужна машина с Debian 12/13 (или контейнер):
```bash
docker run --privileged -it -v "$PWD":/work -w /work debian:bookworm bash
apt-get update && apt-get install -y live-build
./build.sh amd64      # или i386, или all
```
Результат: `out/vtos-2.1-amd64.iso` и `out/SHA256SUMS`. Нужно ~10 ГБ места и интернет.
Своя копия VTOS: `./build.sh amd64 /путь/к/vtos_2_1_fixed.py`.

## Проверка без железа
```bash
qemu-system-x86_64 -m 512 -cdrom out/vtos-2.1-amd64.iso -boot d          # UEFI: добавить -bios OVMF.fd
qemu-system-i386   -m 256 -cdrom out/vtos-2.1-i386.iso  -boot d
```

## Запись на флешку
```bash
sudo dd if=out/vtos-2.1-amd64.iso of=/dev/sdX bs=4M status=progress conv=fsync   # sdX — ВАША флешка, данные на ней сотрутся
```

## Сохранение заметок и настроек между перезапусками
В live-режиме всё в ОЗУ, `~/.config/vtos` и заметки пропадут. Чтобы они сохранялись, создайте на флешке (в свободном месте после ISO) раздел:
```bash
sudo mkfs.ext4 -L persistence /dev/sdX3      # номер раздела свой
sudo mount /dev/sdX3 /mnt && echo "/ union" | sudo tee /mnt/persistence.conf && sudo umount /mnt
```
(параметр `persistence` уже включён в загрузку.)

## Как устроена система
- Загрузка → автологин пользователя `vtos` на tty1 → сразу запускается VTOS (`/etc/profile.d/vtos-autostart.sh` → `/usr/local/bin/vtos-session`).
- «Shutdown VTOS» выключает компьютер (через 5 с, можно нажать `r` — перезапуск VTOS, `s` — обычная оболочка). Если VTOS упал, питание не выключается, показывается ошибка.
- «Reboot VTOS» перезапускает только VTOS, как и раньше.
- Ctrl+Alt+F2…F6 дают обычные консоли; программа лежит в `/opt/vtos/vtos.py`, команда `vtos` работает в любой оболочке.
- Раскладка US/RU (Alt+Shift), консольный шрифт Terminus с кириллицей, таймзона UTC (меняется в VTOS).

## Важно знать
- Пароль пользователя `vtos` — `live`, `sudo` без пароля (стандарт live-систем Debian). Поэтому **экран блокировки VTOS не защищает** от человека с клавиатурой: он может перейти на tty2. Для настоящей защиты нужна установленная система с другим паролем.
- Сборка в этой среде не запускалась (нет сети), конфигурация написана по документации live-build для bookworm. Первую сборку и QEMU-проверку стоит сделать и прислать мне лог `build-*.log`, если что-то не соберётся.
- Raspberry Pi и другие ARM-платы: нужен другой сборщик образов (например, `raspi-image-spec`/debos); можно сделать следующим шагом.

## Сборка без своей Debian-машины (GitHub Actions)
Положите содержимое этой папки в корень нового репозитория на GitHub (вместе с `.github/`), откройте вкладку **Actions → Build VTOS ISOs → Run workflow**. Через ~20–40 минут в артефактах `vtos-amd64` и `vtos-i386` будут готовые ISO.
