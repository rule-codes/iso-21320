# iso-21320

Use this package when you need to write or read ZIP archives of the kind ISO/IEC 21320-1 describes, such as the containers of EPUB, OOXML and ODF documents.

Class: standard.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/iso-21320", branch: "main")`
- `.product(name: "ISO 21320", package: "iso-21320")`
- `.product(name: "ISO 21320 Standard Library Integration", package: "iso-21320")`

## Products

- `ISO 21320` (library)
- `ISO 21320 Standard Library Integration` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### ISO_21320

- `ISO.21320` (enum)
- `ISO.21320.Archive` (struct)
- `ISO.21320.Archive.Directory` (struct)
- `ISO.21320.Archive.Directory.Entry` (struct)
- `ISO.21320.Archive.Directory.Error` (enum)
- `ISO.21320.Archive.Error` (enum)
- `ISO.21320.CRC` (enum)
- `ISO.21320.CRC.32` (enum)
- `ISO.21320.Compression` (enum)
- `ISO.21320.Compression.Method` (enum)
- `ISO.21320.Compression.Setting` (enum)
- `ISO.21320.File` (enum)
- `ISO.21320.File.Entry` (struct)
- `ISO.21320.Name` (struct)
