# iso-21320

Use this package when you need to write or read ZIP archives of the kind ISO/IEC 21320-1 describes, such as the containers of EPUB, OOXML and ODF documents.

Class: standard.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/iso-21320", branch: "main")`
- `.product(name: "ISO 21320", package: "iso-21320")`

For directories and files, ask for the trait `FileSystem`:

- `.package(url: "https://github.com/rule-codes/iso-21320", branch: "main", traits: ["FileSystem"])`
- `.product(name: "ISO 21320 File System", package: "iso-21320")`

## Products

- `ISO 21320` (library)
- `ISO 21320 File System` (library, trait `FileSystem`): `ISO.21320.1.Archive.pack(_:into:)` makes an archive from a file or a directory tree; `ISO.21320.1.Archive.unpack(_:into:)` unpacks one without writing outside the folder.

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
- `ISO.21320.Compression` (enum)
- `ISO.21320.Compression.Method` (enum)
- `ISO.21320.Compression.Setting` (enum)
- `ISO.21320.Name` (struct)
