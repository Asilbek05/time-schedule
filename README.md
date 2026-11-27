# Vaqt

Vaqt — macOS menyu satridan ochiladigan kun rejalagichi. Vaqt bloklarini turkumlang, bajarilgan ishlarni belgilang va 15, 25, 45 yoki 60 daqiqalik fokus seansini boshlang. Eslatmalar va Mac’ga kirganda avtomatik ochish ilova sozlamalarida yoqiladi.

## O‘rnatish

[Vaqt.dmg](landing/Vaqt.dmg) faylini Finder’da oching va **Vaqt.app**’ni **Applications** papkasiga torting. Ilovani Applications’dan ishga tushiring. Soat belgisi menyu satrida paydo bo‘ladi.

Talablar — macOS 14 yoki yangiroq, Apple Silicon yoki Intel.

Reja va fokus holati `~/Library/Application Support/Vaqt/schedule.json` faylida saqlanadi. Ilova akkaunt va internet talab qilmaydi.

## Yig‘ish va landing

Xcode yoki Xcode Command Line Tools o‘rnatilgan Mac’da, loyiha papkasidan quyidagini ishga tushiring.

```sh
./scripts/build-release.sh
```

Skript universal `release/Vaqt.app` va `release/Vaqt.dmg` fayllarini yig‘adi. Landingning yuklab olish tugmalari `landing/Vaqt.dmg` nusxasiga bog‘langan. Sahifani ko‘rish uchun `landing/index.html` faylini brauzerda oching.

Standart yig‘ilma sinov uchun ad-hoc imzolanadi. Ommaviy tarqatish uchun `VAQT_SIGN_IDENTITY` o‘zgaruvchisiga **Developer ID Application** identifikatorini, `VAQT_NOTARY_PROFILE` o‘zgaruvchisiga Keychain’dagi notarytool profilini berib yig‘ing. [Apple notarizatsiya qo‘llanmasi](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)

## Sinovlar

Swift 6 va yangiroq versiyalarda `swift test --disable-xctest` orqali reja saqlanishi, kun chegarasi va fokus taymeri tekshiriladi. Swift 6.4 Command Line Tools’da test makrosini qo‘lda yuklash mumkin.

```sh
swift test --disable-xctest -Xswiftc -load-plugin-library \
  -Xswiftc "$(dirname "$(xcrun --find swiftc)")/../lib/swift/host/plugins/testing/libTestingMacros.dylib"
```
