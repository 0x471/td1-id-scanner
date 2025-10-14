# TD1 ID Reader

A SwiftUI iOS app for reading NFC-enabled identity documents compliant with ICAO 9303 TD1 standard (3-line MRZ format).

## Features
- Reads ICAO 9303 TD1 compliant ID cards via NFC
- Calculates ICAO 9303 check digits automatically
- Retrieves all available data groups (DG1-DG16, COM, SOD)
  - Extracts Security Object Document (SOD)
  - Identifies cryptographic algorithms (RSA, ECDSA, SHA variants)
  - Parses ASN.1 structures and OIDs
  - Locates Document Signing Certificates (DSC)
- Saves data as `.bin`, `.der`, `.hex`, and `.txt`
- Built-in share sheet for exporting files

## Requirements
- iOS 13.0+
- iPhone 7 or later (NFC capability required)
- Xcode 13.0+
- [NFCPassportReader](https://github.com/AndyQ/NFCPassportReader) library

## Supported Documents

Any national ID card following the **ICAO 9303 TD1** standard, including German IDs (Personalausweis), Spanish DNI, Turkish IDs and many other national ID cards worldwide.
**Note:** This app is for TD1 format ID cards only, **not** passports (TD3).

## Extracting Certificates

Use OpenSSL to extract certificates:
```bash
openssl pkcs7 -inform DER -in id_sod_*.der -print_certs -out certs.pem
```

Or use an online ASN.1 decoder: [https://lapo.it/asn1js/](https://lapo.it/asn1js/)